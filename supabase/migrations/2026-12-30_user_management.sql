-- User management permissions:
-- - TECHNICAL_ADMIN / platform_admins: read, create, update, and delete all users across all assemblies
--   (while preserving self-protection and keeping TECHNICAL_ADMIN detached from any congregation/member).
-- - COBE_COORDINATOR and SECRETARY: manage members and non-privileged user accounts of their own assembly only
--   (add, edit, delete), without cross-assembly access or privilege escalation.

create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create or replace function private.is_technical_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.role_id = 'TECHNICAL_ADMIN'
      and p.status = 'active'
  );
$$;

revoke all on function private.is_technical_admin() from public, anon;
grant execute on function private.is_technical_admin() to authenticated;

create or replace function public.is_platform_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.platform_admins pa
    where pa.user_id = (select auth.uid()) and pa.is_active = true
  ) or private.is_technical_admin();
$$;

create or replace function public.can_read_profile(target_profile_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select target_profile_id = (select auth.uid())
    or public.is_platform_admin()
    or exists (
      select 1 from public.profiles target
      where target.id = target_profile_id
        and target.congregation_id is not null
        and (
          public.has_congregation_role(
            target.congregation_id,
            array['SECRETARY', 'COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN']
          )
          or (
            target.group_id is not null
            and public.has_congregation_role(target.congregation_id, array['GROUP_OVERSEER'])
            and public.is_group_overseer(target.group_id)
          )
        )
    );
$$;

create or replace function public.can_manage_profile(target_profile_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select target_profile_id = (select auth.uid())
    or public.is_platform_admin()
    or exists (
      select 1 from public.profiles target
      where target.id = target_profile_id
        and target.congregation_id is not null
        and (
          (
            public.has_congregation_role(target.congregation_id, array['LOCAL_ADMIN'])
            and coalesce(target.role_id, '') <> 'TECHNICAL_ADMIN'
          )
          or (
            public.has_congregation_role(target.congregation_id, array['COBE_COORDINATOR', 'SECRETARY'])
            and coalesce(target.role_id, '') not in ('TECHNICAL_ADMIN', 'LOCAL_ADMIN', 'COBE_COORDINATOR')
          )
        )
    );
$$;

create or replace function public.can_delete_profile(target_profile_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select target_profile_id <> (select auth.uid())
    and (
      public.is_platform_admin()
      or exists (
        select 1 from public.profiles target
        where target.id = target_profile_id
          and target.congregation_id is not null
          and public.has_congregation_role(
            target.congregation_id,
            array['COBE_COORDINATOR', 'SECRETARY', 'LOCAL_ADMIN']
          )
          and coalesce(target.role_id, '') not in ('TECHNICAL_ADMIN', 'LOCAL_ADMIN', 'COBE_COORDINATOR')
      )
    );
$$;

create or replace function public.enforce_profile_security()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_allowed_access_roles text[] := array[
    'PROCLAIMER',
    'GROUP_OVERSEER',
    'SERVICE_OVERSEER',
    'SECRETARY',
    'COBE',
    'COBE_COORDINATOR',
    'LOCAL_ADMIN',
    'VCM_COORDINATOR',
    'TECHNICAL_ADMIN'
  ];
  v_coordinator_assignable_roles text[] := array[
    'PROCLAIMER',
    'GROUP_OVERSEER',
    'SERVICE_OVERSEER',
    'SECRETARY',
    'COBE',
    'VCM_COORDINATOR'
  ];
  v_privileged_roles text[] := array[
    'COBE_COORDINATOR',
    'LOCAL_ADMIN',
    'TECHNICAL_ADMIN'
  ];
begin
  -- Always preserve the TECHNICAL_ADMIN detachment invariant.
  if tg_op = 'INSERT' and new.role_id = 'TECHNICAL_ADMIN'
    and (new.congregation_id is not null or new.group_id is not null) then
    raise exception 'Un administrateur technique ne peut appartenir à aucune assemblée';
  end if;

  if tg_op = 'UPDATE' and (new.role_id = 'TECHNICAL_ADMIN' or old.role_id = 'TECHNICAL_ADMIN')
    and (new.congregation_id is not null or new.group_id is not null) then
    raise exception 'Un administrateur technique ne peut appartenir à aucune assemblée';
  end if;

  if tg_op = 'UPDATE' and new.role_id = 'TECHNICAL_ADMIN'
    and exists (select 1 from public.members m where m.user_id = new.id) then
    raise exception 'Un administrateur technique ne peut pas être lié à une fiche membre';
  end if;

  -- Check group consistency regardless of caller.
  if new.congregation_id is not null and new.group_id is not null and not exists (
    select 1 from public.service_groups sg
    where sg.id = new.group_id and sg.congregation_id = new.congregation_id
  ) then
    raise exception 'Le groupe appartient à une autre congrégation';
  end if;

  -- Service-role / Auth triggers operate with auth.uid() null.
  if (select auth.uid()) is null then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if not public.is_platform_admin() then
      if new.role_id is not null and new.role_id <> 'PROCLAIMER' then
        raise exception 'Un compte ne peut pas s’attribuer un rôle élevé à sa création';
      end if;
    elsif new.role_id is not null and not (new.role_id = any(v_allowed_access_roles)) then
      raise exception 'Les fonctions et attributions se gèrent dans les tables dédiées';
    end if;
    return new;
  end if;

  if tg_op = 'UPDATE' then
    if public.is_platform_admin() then
      if old.id = (select auth.uid()) and (
        new.congregation_id is distinct from old.congregation_id
        or new.role_id is distinct from old.role_id
        or new.group_id is distinct from old.group_id
        or new.status is distinct from old.status
      ) then
        raise exception 'Un administrateur technique ne peut pas modifier son propre rôle, statut ou rattachement';
      end if;
      if new.role_id is distinct from old.role_id and new.role_id is not null
        and not (new.role_id = any(v_allowed_access_roles)) then
        raise exception 'Les fonctions et attributions se gèrent dans les tables dédiées';
      end if;
      return new;
    end if;

    -- Non-platform actors (COBE_COORDINATOR, SECRETARY, LOCAL_ADMIN, or self).
    if new.email is distinct from old.email then
      raise exception 'Seul un administrateur technique peut modifier l’e-mail d’un profil';
    end if;

    if new.congregation_id is distinct from old.congregation_id then
      raise exception 'Seul un administrateur technique peut déplacer un utilisateur vers une autre assemblée';
    end if;

    if old.id = (select auth.uid()) and (
      new.role_id is distinct from old.role_id
      or new.group_id is distinct from old.group_id
      or new.status is distinct from old.status
    ) then
      raise exception 'Vous ne pouvez pas modifier votre propre rôle, groupe ou statut';
    end if;

    if old.id <> (select auth.uid()) and coalesce(old.role_id, '') = any(v_privileged_roles) then
      raise exception 'Seul un administrateur technique peut modifier un compte privilégié';
    end if;

    if new.role_id is distinct from old.role_id then
      if not public.has_congregation_role(old.congregation_id, array['COBE_COORDINATOR']) then
        raise exception 'Seul le coordinateur COBE ou un administrateur technique peut attribuer un rôle';
      end if;
      if new.role_id is null or not (new.role_id = any(v_coordinator_assignable_roles)) then
        raise exception 'Seul un administrateur technique peut attribuer ce rôle';
      end if;
    end if;

    if (
      new.group_id is distinct from old.group_id
      or new.status is distinct from old.status
      or (
        old.id <> (select auth.uid())
        and (
          new.full_name is distinct from old.full_name
          or new.phone is distinct from old.phone
        )
      )
    ) and not public.has_congregation_role(old.congregation_id, array['COBE_COORDINATOR', 'SECRETARY', 'LOCAL_ADMIN']) then
      raise exception 'Seul un administrateur local, le coordinateur, le secrétaire ou un administrateur technique peut modifier ce compte';
    end if;
  end if;

  return new;
end;
$$;

-- Members RLS: allow COBE_COORDINATOR and SECRETARY to add, edit, and delete members in their own assembly.
create or replace function public.can_create_member(
  target_congregation_id uuid,
  target_user_id uuid,
  target_group_id uuid,
  target_role text
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_congregation_member(target_congregation_id)
    and not public.has_congregation_role(target_congregation_id, array['PROCLAIMER'])
    and (
      public.has_congregation_role(target_congregation_id, array['COBE_COORDINATOR', 'SECRETARY', 'LOCAL_ADMIN'])
      or (
        target_user_id = (select auth.uid())
        and target_group_id is null
        and target_role = 'Proclamateur'
      )
      or (
        target_group_id is not null
        and public.has_congregation_role(target_congregation_id, array['GROUP_OVERSEER'])
        and public.is_group_overseer(target_group_id)
        and (target_user_id is null or target_user_id = (select auth.uid()))
        and target_role = 'Proclamateur'
      )
    );
$$;

create or replace function public.can_write_member(target_member_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.members m
    where m.id = target_member_id
      and public.is_congregation_member(m.congregation_id)
      and (
        m.user_id = (select auth.uid())
        or public.has_congregation_role(m.congregation_id, array['COBE_COORDINATOR', 'SECRETARY', 'LOCAL_ADMIN'])
        or (
          m.group_id is not null
          and public.has_congregation_role(m.congregation_id, array['GROUP_OVERSEER'])
          and public.is_group_overseer(m.group_id)
        )
      )
  );
$$;

create or replace function public.enforce_main_data_integrity()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_congregation_id uuid;
begin
  if (select auth.uid()) is null then
    return new;
  end if;
  v_congregation_id := new.congregation_id;
  if tg_op = 'UPDATE' and new.congregation_id is distinct from old.congregation_id then
    raise exception 'La congrégation d’une donnée ne peut pas être modifiée';
  end if;
  if tg_table_name = 'members' then
    if tg_op = 'INSERT' and new.user_id = (select auth.uid())
      and new.id <> 'm_' || (select auth.uid())::text
      and not public.has_congregation_role(v_congregation_id, array['COBE_COORDINATOR', 'SECRETARY', 'LOCAL_ADMIN']) then
      raise exception 'Le membre lié à votre compte doit utiliser son identifiant réservé';
    end if;
    if new.user_id is not null and not exists (
      select 1 from public.profiles p
      where p.id = new.user_id and p.congregation_id = v_congregation_id and p.status = 'active'
    ) then
      raise exception 'L’utilisateur appartient à une autre congrégation';
    end if;
    if new.group_id is not null and not exists (
      select 1 from public.service_groups sg
      where sg.id = new.group_id and sg.congregation_id = v_congregation_id
    ) then
      raise exception 'Le groupe appartient à une autre congrégation';
    end if;
    if tg_op = 'UPDATE' and not public.has_congregation_role(v_congregation_id, array['COBE_COORDINATOR', 'SECRETARY', 'LOCAL_ADMIN']) then
      if new.user_id is distinct from old.user_id
        or new.group_id is distinct from old.group_id
        or new.role is distinct from old.role then
        raise exception 'Seul un responsable autorisé peut modifier ces champs de membre';
      end if;
    end if;
  elsif tg_table_name = 'service_reports' then
    if new.member_id is not null and not exists (
      select 1 from public.members m where m.id = new.member_id and m.congregation_id = v_congregation_id
    ) then
      raise exception 'Le membre appartient à une autre congrégation';
    end if;
    if new.owner_user_id is not null and new.member_id is not null and not exists (
      select 1 from public.members m
      where m.id = new.member_id and m.user_id = new.owner_user_id
    ) then
      raise exception 'Le propriétaire du rapport ne correspond pas au membre lié';
    end if;
    if new.owner_user_id is not null and not exists (
      select 1 from public.profiles p where p.id = new.owner_user_id and p.congregation_id = v_congregation_id
    ) then
      raise exception 'Le propriétaire du rapport appartient à une autre congrégation';
    end if;
    if new.group_id is not null and not exists (
      select 1 from public.service_groups sg where sg.id = new.group_id and sg.congregation_id = v_congregation_id
    ) then
      raise exception 'Le groupe appartient à une autre congrégation';
    end if;
    if tg_op = 'UPDATE' and not public.has_congregation_role(v_congregation_id, array['SECRETARY', 'LOCAL_ADMIN']) then
      if new.member_id is distinct from old.member_id
        or new.owner_user_id is distinct from old.owner_user_id
        or new.group_id is distinct from old.group_id
        or new.is_locked is distinct from old.is_locked then
        raise exception 'Seul le secrétaire ou un administrateur local peut modifier ces champs de rapport';
      end if;
      if old.is_locked then
        raise exception 'Le rapport verrouillé ne peut pas être modifié';
      end if;
    end if;
  elsif tg_table_name = 'tasks' then
    if new.assignee_member_id is not null and not exists (
      select 1 from public.members m where m.id = new.assignee_member_id and m.congregation_id = v_congregation_id
    ) then
      raise exception 'Le membre assigné appartient à une autre congrégation';
    end if;
    if new.assignee_user_id is not null and new.assignee_member_id is not null and not exists (
      select 1 from public.members m
      where m.id = new.assignee_member_id and m.user_id = new.assignee_user_id
    ) then
      raise exception 'L’assignataire ne correspond pas au membre lié';
    end if;
    if new.assignee_user_id is not null and not exists (
      select 1 from public.profiles p where p.id = new.assignee_user_id and p.congregation_id = v_congregation_id
    ) then
      raise exception 'L’assignataire appartient à une autre congrégation';
    end if;
    if new.group_id is not null and not exists (
      select 1 from public.service_groups sg where sg.id = new.group_id and sg.congregation_id = v_congregation_id
    ) then
      raise exception 'Le groupe appartient à une autre congrégation';
    end if;
    if tg_op = 'UPDATE' and not public.has_congregation_role(v_congregation_id, array['COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN']) then
      if new.assignee_user_id is distinct from old.assignee_user_id
        or new.assignee_member_id is distinct from old.assignee_member_id
        or new.group_id is distinct from old.group_id then
        raise exception 'Seul un ancien ou un administrateur local peut réassigner une tâche';
      end if;
    end if;
  end if;
  return new;
end;
$$;

-- Update RLS policies on profiles, members, and service_groups.
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles
for select to authenticated
using (public.can_read_profile(id));

drop policy if exists profiles_insert on public.profiles;
create policy profiles_insert on public.profiles
for insert to authenticated
with check (public.is_platform_admin());

drop policy if exists profiles_update on public.profiles;
create policy profiles_update on public.profiles
for update to authenticated
using (public.can_manage_profile(id))
with check (public.can_manage_profile(id));

drop policy if exists profiles_delete on public.profiles;
create policy profiles_delete on public.profiles
for delete to authenticated
using (public.can_delete_profile(id));

drop policy if exists members_delete on public.members;
create policy members_delete on public.members
for delete to authenticated
using (public.has_congregation_role(congregation_id, array['COBE_COORDINATOR', 'SECRETARY', 'LOCAL_ADMIN']));

drop policy if exists service_groups_select on public.service_groups;
create policy service_groups_select on public.service_groups
for select to authenticated
using (
  public.is_platform_admin()
  or (
    public.is_congregation_member(congregation_id)
    and (
      public.has_congregation_role(congregation_id, array['SERVICE_OVERSEER', 'LOCAL_ADMIN', 'COBE_COORDINATOR', 'SECRETARY'])
      or public.is_group_overseer(id)
    )
  )
);

-- Keep explicit execution grants tight.
do $$
declare
  r record;
begin
  for r in select p.oid::regprocedure as signature
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public'
    and p.proname in (
      'is_platform_admin',
      'can_read_profile',
      'can_manage_profile',
      'can_delete_profile',
      'enforce_profile_security',
      'can_create_member',
      'can_write_member',
      'enforce_main_data_integrity'
    ) loop
    execute format('revoke all on function %s from public, anon', r.signature);
    execute format('grant execute on function %s to authenticated, service_role', r.signature);
  end loop;
end;
$$;
