// Supabase Edge Function: manage-users
// Handles privileged Auth + Profile user management securely on the server side.
// - TECHNICAL_ADMIN / platform_admins: create, update, delete users across all assemblies.
// - COBE_COORDINATOR / SECRETARY / LOCAL_ADMIN: create, update, delete non-privileged members of their own assembly only.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.8';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS'
};

const ACCESS_ROLES = new Set([
  'PROCLAIMER',
  'GROUP_OVERSEER',
  'SERVICE_OVERSEER',
  'SECRETARY',
  'COBE',
  'COBE_COORDINATOR',
  'LOCAL_ADMIN',
  'VCM_COORDINATOR',
  'TECHNICAL_ADMIN'
]);

const COORDINATOR_ASSIGNABLE_ROLES = new Set([
  'PROCLAIMER',
  'GROUP_OVERSEER',
  'SERVICE_OVERSEER',
  'SECRETARY',
  'COBE',
  'VCM_COORDINATOR'
]);

const PRIVILEGED_ROLES = new Set([
  'COBE_COORDINATOR',
  'LOCAL_ADMIN',
  'TECHNICAL_ADMIN'
]);

const VALID_STATUSES = new Set(['pending', 'active', 'suspended']);

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...CORS_HEADERS,
      'Content-Type': 'application/json'
    }
  });
}

function cleanText(value: unknown, maxLen = 200): string {
  return String(value ?? '').trim().slice(0, maxLen);
}

function isValidEmail(email: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email);
}

async function writeAuditLog(
  adminClient: ReturnType<typeof createClient>,
  entry: {
    congregation_id: string | null;
    actor_user_id: string;
    action: 'insert' | 'update' | 'delete';
    entity_id: string;
    old_values: Record<string, unknown> | null;
    new_values: Record<string, unknown> | null;
  }
) {
  await adminClient.from('audit_logs').insert({
    congregation_id: entry.congregation_id,
    actor_user_id: entry.actor_user_id,
    action: entry.action,
    entity_type: 'profiles',
    entity_id: entry.entity_id,
    old_values: entry.old_values,
    new_values: entry.new_values
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: CORS_HEADERS });
  }
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Méthode non autorisée.' }, 405);
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return jsonResponse({ error: 'Configuration serveur Supabase incomplète.' }, 500);
  }

  const authHeader = req.headers.get('Authorization');
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return jsonResponse({ error: 'Authentification requise.' }, 401);
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { autoRefreshToken: false, persistSession: false }
  });
  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false }
  });

  const { data: userData, error: userError } = await userClient.auth.getUser();
  if (userError || !userData?.user) {
    return jsonResponse({ error: 'Session invalide ou expirée.' }, 401);
  }
  const callerId = userData.user.id;

  const [{ data: callerProfile, error: callerProfileError }, { data: platformAdminRow }] = await Promise.all([
    adminClient.from('profiles').select('id, role_id, congregation_id, status').eq('id', callerId).maybeSingle(),
    adminClient.from('platform_admins').select('user_id, is_active').eq('user_id', callerId).maybeSingle()
  ]);

  if (callerProfileError || !callerProfile || callerProfile.status !== 'active') {
    return jsonResponse({ error: 'Profil appelant inactif ou introuvable.' }, 403);
  }

  const isTechnicalAdmin = Boolean(platformAdminRow?.is_active) || callerProfile.role_id === 'TECHNICAL_ADMIN';
  const isCoordinator = !isTechnicalAdmin && callerProfile.role_id === 'COBE_COORDINATOR' && Boolean(callerProfile.congregation_id);
  const isSecretary = !isTechnicalAdmin && callerProfile.role_id === 'SECRETARY' && Boolean(callerProfile.congregation_id);
  const isLocalAdmin = !isTechnicalAdmin && callerProfile.role_id === 'LOCAL_ADMIN' && Boolean(callerProfile.congregation_id);

  if (!isTechnicalAdmin && !isCoordinator && !isSecretary && !isLocalAdmin) {
    return jsonResponse({ error: 'Vous n’êtes pas autorisé à gérer les utilisateurs.' }, 403);
  }

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: 'Requête JSON invalide.' }, 400);
  }

  const action = cleanText(body.action, 32);

  // Verify assembly and group consistency.
  async function validateCongregationAndGroup(congregationId: string | null, groupId: string | null) {
    if (congregationId) {
      const { data: cg, error: cgError } = await adminClient
        .from('congregations')
        .select('id, status')
        .eq('id', congregationId)
        .maybeSingle();
      if (cgError || !cg) return 'Assemblée introuvable.';
    }
    if (groupId) {
      if (!congregationId) return 'Un groupe nécessite une assemblée.';
      const { data: sg, error: sgError } = await adminClient
        .from('service_groups')
        .select('id, congregation_id')
        .eq('id', groupId)
        .maybeSingle();
      if (sgError || !sg || sg.congregation_id !== congregationId) {
        return 'Le groupe sélectionné n’appartient pas à cette assemblée.';
      }
    }
    return null;
  }

  if (action === 'create') {
    const fullName = cleanText(body.full_name, 120);
    const email = cleanText(body.email, 254).toLowerCase();
    const password = String(body.password ?? '');
    const phone = cleanText(body.phone, 40) || null;
    let roleId = cleanText(body.role_id, 64) || 'PROCLAIMER';
    let congregationId = body.congregation_id ? cleanText(body.congregation_id, 64) : null;
    let groupId = body.group_id ? cleanText(body.group_id, 64) : null;
    let status = cleanText(body.status, 32) || 'active';

    if (!fullName) return jsonResponse({ error: 'Le nom complet est obligatoire.' }, 400);
    if (!email || !isValidEmail(email)) return jsonResponse({ error: 'Adresse e-mail invalide.' }, 400);
    if (password.length < 8) return jsonResponse({ error: 'Le mot de passe doit contenir au moins 8 caractères.' }, 400);
    if (!VALID_STATUSES.has(status)) status = 'active';

    if (isTechnicalAdmin) {
      if (!ACCESS_ROLES.has(roleId)) {
        return jsonResponse({ error: 'Rôle d’accès invalide.' }, 400);
      }
      if (roleId === 'TECHNICAL_ADMIN') {
        congregationId = null;
        groupId = null;
      } else if (status === 'active' && !congregationId) {
        return jsonResponse({ error: 'Un compte actif doit être rattaché à une assemblée (sauf administrateur technique).' }, 400);
      }
    } else {
      // Coordinator, Secretary, or Local Admin: strictly scoped to own assembly.
      congregationId = callerProfile.congregation_id;
      if (isCoordinator) {
        if (!COORDINATOR_ASSIGNABLE_ROLES.has(roleId)) {
          return jsonResponse({ error: 'Ce rôle est réservé à l’administrateur technique.' }, 403);
        }
      } else {
        // Secretary / Local Admin create regular members (PROCLAIMER).
        roleId = 'PROCLAIMER';
      }
      if (status === 'pending') status = 'active';
    }

    const validationError = await validateCongregationAndGroup(congregationId, groupId);
    if (validationError) return jsonResponse({ error: validationError }, 400);

    const { data: created, error: createError } = await adminClient.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      user_metadata: { full_name: fullName }
    });

    if (createError || !created?.user) {
      const msg = createError?.message || 'Impossible de créer le compte.';
      const statusCode = /already|exists|registered/i.test(msg) ? 409 : 400;
      return jsonResponse({ error: msg }, statusCode);
    }

    const newUserId = created.user.id;
    const profileValues = {
      id: newUserId,
      email,
      full_name: fullName,
      phone,
      congregation_id: congregationId,
      group_id: groupId,
      role_id: roleId,
      status
    };

    const { data: savedProfile, error: profileError } = await adminClient
      .from('profiles')
      .upsert(profileValues, { onConflict: 'id' })
      .select('id, full_name, email, phone, role_id, congregation_id, group_id, status, created_at')
      .single();

    if (profileError) {
      // Roll back the auth user to avoid orphaned accounts.
      await adminClient.auth.admin.deleteUser(newUserId);
      return jsonResponse({ error: profileError.message || 'Impossible d’enregistrer le profil.' }, 400);
    }

    await writeAuditLog(adminClient, {
      congregation_id: savedProfile.congregation_id,
      actor_user_id: callerId,
      action: 'insert',
      entity_id: newUserId,
      old_values: null,
      new_values: savedProfile as Record<string, unknown>
    });

    return jsonResponse({ user: savedProfile }, 201);
  }

  if (action === 'update') {
    const targetUserId = cleanText(body.user_id, 64);
    if (!targetUserId) return jsonResponse({ error: 'Identifiant utilisateur manquant.' }, 400);

    const { data: existing, error: existingError } = await adminClient
      .from('profiles')
      .select('id, full_name, email, phone, role_id, congregation_id, group_id, status')
      .eq('id', targetUserId)
      .maybeSingle();

    if (existingError || !existing) {
      return jsonResponse({ error: 'Utilisateur introuvable.' }, 404);
    }

    const isSelf = targetUserId === callerId;
    if (!isTechnicalAdmin) {
      if (!existing.congregation_id || existing.congregation_id !== callerProfile.congregation_id) {
        return jsonResponse({ error: 'Vous ne pouvez gérer que les membres de votre assemblée.' }, 403);
      }
      if (!isSelf && PRIVILEGED_ROLES.has(String(existing.role_id || ''))) {
        return jsonResponse({ error: 'Seul un administrateur technique peut modifier un compte privilégié.' }, 403);
      }
    }

    const fullName = body.full_name !== undefined ? cleanText(body.full_name, 120) : existing.full_name;
    const phone = body.phone !== undefined ? (cleanText(body.phone, 40) || null) : existing.phone;
    const newPassword = body.password ? String(body.password) : '';

    if (!fullName) return jsonResponse({ error: 'Le nom complet est obligatoire.' }, 400);
    if (newPassword && newPassword.length < 8) {
      return jsonResponse({ error: 'Le nouveau mot de passe doit contenir au moins 8 caractères.' }, 400);
    }

    let nextEmail = existing.email;
    let nextRoleId = existing.role_id;
    let nextCongregationId = existing.congregation_id;
    let nextGroupId = existing.group_id;
    let nextStatus = existing.status;

    if (isTechnicalAdmin) {
      if (body.email !== undefined) {
        const candidateEmail = cleanText(body.email, 254).toLowerCase();
        if (!candidateEmail || !isValidEmail(candidateEmail)) {
          return jsonResponse({ error: 'Adresse e-mail invalide.' }, 400);
        }
        nextEmail = candidateEmail;
      }
      if (!isSelf) {
        if (body.role_id !== undefined) {
          const candidateRole = cleanText(body.role_id, 64);
          if (!ACCESS_ROLES.has(candidateRole)) {
            return jsonResponse({ error: 'Rôle d’accès invalide.' }, 400);
          }
          nextRoleId = candidateRole;
        }
        if (body.congregation_id !== undefined) {
          nextCongregationId = body.congregation_id ? cleanText(body.congregation_id, 64) : null;
        }
        if (body.group_id !== undefined) {
          nextGroupId = body.group_id ? cleanText(body.group_id, 64) : null;
        }
        if (body.status !== undefined) {
          const candidateStatus = cleanText(body.status, 32);
          if (!VALID_STATUSES.has(candidateStatus)) {
            return jsonResponse({ error: 'Statut invalide.' }, 400);
          }
          nextStatus = candidateStatus;
        }
        if (nextRoleId === 'TECHNICAL_ADMIN') {
          nextCongregationId = null;
          nextGroupId = null;
          const { data: linkedMember } = await adminClient
            .from('members')
            .select('id')
            .eq('user_id', targetUserId)
            .maybeSingle();
          if (linkedMember) {
            return jsonResponse({ error: 'Impossible d’attribuer TECHNICAL_ADMIN à un compte déjà lié à une fiche membre.' }, 400);
          }
        }
        if (nextCongregationId !== existing.congregation_id && body.group_id === undefined) {
          nextGroupId = null;
        }
      }
    } else {
      // Coordinator / Secretary / Local Admin: never change email or congregation.
      if (!isSelf) {
        if (body.group_id !== undefined) {
          nextGroupId = body.group_id ? cleanText(body.group_id, 64) : null;
        }
        if (body.status !== undefined) {
          const candidateStatus = cleanText(body.status, 32);
          if (!VALID_STATUSES.has(candidateStatus)) {
            return jsonResponse({ error: 'Statut invalide.' }, 400);
          }
          nextStatus = candidateStatus;
        }
        if (isCoordinator && body.role_id !== undefined) {
          const candidateRole = cleanText(body.role_id, 64);
          if (candidateRole !== existing.role_id) {
            if (!COORDINATOR_ASSIGNABLE_ROLES.has(candidateRole)) {
              return jsonResponse({ error: 'Seul un administrateur technique peut attribuer ce rôle.' }, 403);
            }
            nextRoleId = candidateRole;
          }
        }
      }
    }

    const validationError = await validateCongregationAndGroup(nextCongregationId, nextGroupId);
    if (validationError) return jsonResponse({ error: validationError }, 400);

    const authUpdates: Record<string, unknown> = {
      user_metadata: { full_name: fullName }
    };
    if (nextEmail && nextEmail !== existing.email) authUpdates.email = nextEmail;
    if (newPassword) authUpdates.password = newPassword;

    if (authUpdates.email || authUpdates.password || fullName !== existing.full_name) {
      const { error: authUpdateError } = await adminClient.auth.admin.updateUserById(targetUserId, authUpdates);
      if (authUpdateError) {
        return jsonResponse({ error: authUpdateError.message || 'Impossible de mettre à jour le compte Auth.' }, 400);
      }
    }

    const { data: updatedProfile, error: updateError } = await adminClient
      .from('profiles')
      .update({
        full_name: fullName,
        email: nextEmail,
        phone,
        role_id: nextRoleId,
        congregation_id: nextCongregationId,
        group_id: nextGroupId,
        status: nextStatus
      })
      .eq('id', targetUserId)
      .select('id, full_name, email, phone, role_id, congregation_id, group_id, status, created_at')
      .single();

    if (updateError) {
      return jsonResponse({ error: updateError.message || 'Impossible de mettre à jour le profil.' }, 400);
    }

    await writeAuditLog(adminClient, {
      congregation_id: updatedProfile.congregation_id,
      actor_user_id: callerId,
      action: 'update',
      entity_id: targetUserId,
      old_values: existing as Record<string, unknown>,
      new_values: updatedProfile as Record<string, unknown>
    });

    return jsonResponse({ user: updatedProfile }, 200);
  }

  if (action === 'delete') {
    const targetUserId = cleanText(body.user_id, 64);
    if (!targetUserId) return jsonResponse({ error: 'Identifiant utilisateur manquant.' }, 400);
    if (targetUserId === callerId) {
      return jsonResponse({ error: 'Vous ne pouvez pas supprimer votre propre compte.' }, 400);
    }

    const { data: existing, error: existingError } = await adminClient
      .from('profiles')
      .select('id, full_name, email, phone, role_id, congregation_id, group_id, status')
      .eq('id', targetUserId)
      .maybeSingle();

    if (existingError || !existing) {
      return jsonResponse({ error: 'Utilisateur introuvable.' }, 404);
    }

    if (!isTechnicalAdmin) {
      if (!existing.congregation_id || existing.congregation_id !== callerProfile.congregation_id) {
        return jsonResponse({ error: 'Vous ne pouvez supprimer que les membres de votre assemblée.' }, 403);
      }
      if (PRIVILEGED_ROLES.has(String(existing.role_id || ''))) {
        return jsonResponse({ error: 'Seul un administrateur technique peut supprimer un compte privilégié.' }, 403);
      }
    }

    const { error: deleteError } = await adminClient.auth.admin.deleteUser(targetUserId);
    if (deleteError) {
      return jsonResponse({ error: deleteError.message || 'Impossible de supprimer le compte utilisateur.' }, 400);
    }

    await writeAuditLog(adminClient, {
      congregation_id: existing.congregation_id,
      actor_user_id: callerId,
      action: 'delete',
      entity_id: targetUserId,
      old_values: existing as Record<string, unknown>,
      new_values: null
    });

    return jsonResponse({ deleted: true, id: targetUserId }, 200);
  }

  return jsonResponse({ error: 'Action non prise en charge.' }, 400);
});
