create table if not exists public.role_permissions (
  role_id text not null references public.roles(id) on delete cascade,
  permission_id text not null references public.permissions(id) on delete cascade,
  primary key (role_id, permission_id)
);

alter table public.role_permissions enable row level security;

insert into public.roles (id, label_fr, label_en, label_sw, is_platform_scope) values
  ('PROCLAIMER', 'Proclamateur', 'Publisher', 'Mshauri', false),
  ('GROUP_OVERSEER', 'Surveillant de groupe', 'Group overseer', 'Msimamizi wa kikundi', false),
  ('SERVICE_OVERSEER', 'Surveillant du territoire', 'Territory overseer', 'Msimamizi wa eneo', false),
  ('SECRETARY', 'Secrétaire', 'Secretary', 'Katibu', false),
  ('COBE', 'Anciens', 'Elders', 'Wazee', false),
  ('LOCAL_ADMIN', 'Administrateur local', 'Local administrator', 'Msimamizi wa ndani', false),
  ('VCM_COORDINATOR', 'Coordinateur VCM', 'VCM coordinator', 'Mratibu wa VCM', false),
  ('TECHNICAL_ADMIN', 'Administrateur technique', 'Technical administrator', 'Msimamizi wa kiufundi', true)
on conflict (id) do nothing;

insert into public.permissions (id, description) values
  ('users.manage_central', 'Gestion centralisée des utilisateurs et des rôles techniques'),
  ('users.manage_local', 'Gestion des utilisateurs dans sa congrégation'),
  ('profiles.read_congregation', 'Lecture des profils dans sa congrégation'),
  ('publishers.read_own', 'Lecture de son propre profil de proclamateur'),
  ('publishers.write_own', 'Modification de son propre profil de proclamateur'),
  ('publishers.read_group', 'Lecture des proclamateurs de son groupe'),
  ('publishers.write_group', 'Modification des proclamateurs de son groupe'),
  ('publishers.read_all', 'Lecture de tous les proclamateurs de la congrégation'),
  ('publishers.manage', 'Gestion de tous les proclamateurs de la congrégation'),
  ('reports.read_own', 'Lecture de ses propres rapports'),
  ('reports.write_own', 'Création et modification de ses propres rapports'),
  ('reports.read_group', 'Lecture des rapports de son groupe'),
  ('reports.write_group', 'Création et modification des rapports de son groupe'),
  ('reports.read_all', 'Lecture de tous les rapports de la congrégation'),
  ('reports.manage', 'Gestion et verrouillage de tous les rapports'),
  ('pioneer.read_own', 'Lecture de ses propres records de pionnier'),
  ('pioneer.write_own', 'Création et modification de ses propres records de pionnier'),
  ('pioneer.read_group', 'Lecture des records de pionnier de son groupe'),
  ('pioneer.write_group', 'Création et modification des records de son groupe'),
  ('pioneer.read_all', 'Lecture de tous les records de pionnier'),
  ('pioneer.manage', 'Gestion de tous les records de pionnier'),
  ('groups.read_own', 'Lecture de son propre groupe'),
  ('groups.write_own', 'Modification de son propre groupe'),
  ('groups.read_all', 'Lecture de tous les groupes'),
  ('groups.manage', 'Gestion de tous les groupes'),
  ('territories.read_own', 'Lecture de ses propres territoires'),
  ('territories.write_own', 'Modification de ses propres affectations de territoires'),
  ('territories.read_group', 'Lecture des territoires de son groupe'),
  ('territories.write_group', 'Modification des territoires de son groupe'),
  ('territories.read_all', 'Lecture de tous les territoires'),
  ('territories.manage', 'Gestion de tous les territoires et affectations'),
  ('tasks.read_own', 'Lecture de ses propres tâches'),
  ('tasks.write_own', 'Création et modification de ses propres tâches'),
  ('tasks.read_group', 'Lecture des tâches de son groupe'),
  ('tasks.write_group', 'Création et modification des tâches de son groupe'),
  ('tasks.read_all', 'Lecture de toutes les tâches'),
  ('tasks.manage', 'Gestion de toutes les tâches'),
  ('meetings.read', 'Lecture des programmes et décisions de réunion'),
  ('meetings.manage', 'Gestion des programmes, ordres du jour et affectations'),
  ('visits.manage', 'Gestion des visites de groupe'),
  ('documents.read_confidential', 'Lecture des documents confidentiels'),
  ('documents.manage', 'Gestion des documents'),
  ('notifications.manage', 'Gestion des notifications'),
  ('notifications.read_all', 'Lecture des notifications de congrégation'),
  ('audit.read', 'Lecture du journal d’audit de la congrégation'),
  ('consent.read_own', 'Lecture de son propre consentement S-290'),
  ('consent.write_own', 'Enregistrement de son propre consentement S-290'),
  ('consent.read_all', 'Lecture des consentements S-290 de la congrégation'),
  ('consent.manage', 'Gestion des consentements S-290')
on conflict (id) do nothing;

insert into public.role_permissions (role_id, permission_id)
select r.role_id, p.permission_id
from (values
  ('PROCLAIMER', array['publishers.read_own', 'publishers.write_own', 'reports.read_own', 'reports.write_own', 'pioneer.read_own', 'pioneer.write_own', 'territories.read_own', 'territories.write_own', 'tasks.read_own', 'tasks.write_own', 'consent.read_own', 'consent.write_own']::text[]),
  ('GROUP_OVERSEER', array['publishers.read_group', 'publishers.write_group', 'reports.read_group', 'reports.write_group', 'pioneer.read_group', 'pioneer.write_group', 'groups.read_own', 'groups.write_own', 'territories.read_group', 'territories.write_group', 'tasks.read_group', 'tasks.write_group', 'visits.manage']::text[]),
  ('SERVICE_OVERSEER', array['groups.read_all', 'groups.manage', 'territories.read_all', 'territories.manage', 'visits.manage']::text[]),
  ('SECRETARY', array['profiles.read_congregation', 'publishers.read_all', 'reports.read_all', 'reports.manage', 'pioneer.read_all', 'pioneer.manage', 'tasks.read_own', 'tasks.write_own', 'documents.read_confidential', 'audit.read', 'consent.read_all', 'consent.manage']::text[]),
  ('COBE', array['profiles.read_congregation', 'publishers.read_all', 'reports.read_all', 'pioneer.read_all', 'groups.read_all', 'territories.read_all', 'tasks.read_all', 'tasks.manage', 'meetings.read', 'meetings.manage', 'documents.read_confidential', 'audit.read', 'consent.read_all']::text[]),
  ('LOCAL_ADMIN', array['users.manage_local', 'profiles.read_congregation', 'publishers.read_all', 'publishers.manage', 'reports.read_all', 'reports.manage', 'pioneer.read_all', 'pioneer.manage', 'groups.read_all', 'groups.manage', 'territories.read_all', 'territories.manage', 'tasks.read_all', 'tasks.manage', 'meetings.read', 'meetings.manage', 'visits.manage', 'documents.read_confidential', 'documents.manage', 'notifications.manage', 'notifications.read_all', 'audit.read', 'consent.read_all', 'consent.manage']::text[]),
  ('VCM_COORDINATOR', array['meetings.read', 'meetings.manage']::text[]),
  ('TECHNICAL_ADMIN', array['users.manage_central']::text[])
) as r(role_id, permission_ids)
cross join lateral unnest(r.permission_ids) as p(permission_id)
on conflict do nothing;

insert into public.role_permissions (role_id, permission_id)
select r.id, p.id
from public.roles r
cross join public.permissions p
where r.id <> 'TECHNICAL_ADMIN'
  and p.id in (
    'publishers.read_own', 'publishers.write_own',
    'reports.read_own', 'reports.write_own',
    'pioneer.read_own', 'pioneer.write_own',
    'territories.read_own', 'territories.write_own',
    'tasks.read_own', 'tasks.write_own',
    'consent.read_own', 'consent.write_own'
  )
on conflict do nothing;

alter table public.service_groups add column if not exists overseer_user_id uuid references public.profiles(id);
alter table public.service_groups add column if not exists assistant_user_id uuid references public.profiles(id);
alter table public.territories add column if not exists assigned_to_user_id uuid references public.profiles(id);
alter table public.territory_assignments add column if not exists assignee_user_id uuid references public.profiles(id);
alter table public.audit_logs add column if not exists old_values jsonb;
alter table public.audit_logs add column if not exists new_values jsonb;
alter table public.audit_logs add column if not exists changed_fields text[] not null default '{}'::text[];

create table if not exists public.publisher_consents (
  id uuid primary key default gen_random_uuid(),
  congregation_id uuid not null references public.congregations(id),
  publisher_id uuid not null references public.publishers(id),
  form_code text not null default 'S-290' check (form_code = 'S-290'),
  form_version text not null default '1.0',
  consent_given boolean not null default false,
  consent_date date,
  captured_by uuid references public.profiles(id),
  captured_at timestamptz not null default now(),
  withdrawn_at timestamptz,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (publisher_id, form_code, form_version)
);

alter table public.publisher_consents enable row level security;

create or replace function public.is_platform_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.platform_admins pa
    where pa.user_id = auth.uid() and pa.is_active = true
  );
$$;

create or replace function public.is_congregation_member(target_cong_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select not public.is_platform_admin() and exists (
    select 1 from public.congregation_memberships cm
    join public.congregations c on c.id = cm.congregation_id
    where cm.congregation_id = target_cong_id
      and cm.user_id = auth.uid()
      and cm.status = 'active'
      and c.status = 'active'
  );
$$;

create or replace function public.has_congregation_role(target_cong_id uuid, allowed_roles text[])
returns boolean language sql stable security definer set search_path = '' as $$
  select not public.is_platform_admin() and exists (
    select 1 from public.user_roles ur
    join public.congregation_memberships cm
      on cm.congregation_id = ur.congregation_id and cm.user_id = ur.user_id
    join public.congregations c on c.id = ur.congregation_id
    where ur.congregation_id = target_cong_id
      and ur.user_id = auth.uid()
      and cm.status = 'active'
      and c.status = 'active'
      and ur.role_id = any(allowed_roles)
  );
$$;

create or replace function public.is_user_congregation_member(target_cong_id uuid, target_user_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.congregation_memberships cm
    join public.congregations c on c.id = cm.congregation_id
    where cm.congregation_id = target_cong_id
      and cm.user_id = target_user_id
      and cm.status = 'active'
      and c.status = 'active'
  );
$$;

create or replace function public.has_congregation_permission(target_cong_id uuid, permission_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select not public.is_platform_admin() and exists (
    select 1 from public.user_roles ur
    join public.congregation_memberships cm
      on cm.congregation_id = ur.congregation_id and cm.user_id = ur.user_id
    join public.congregations c on c.id = ur.congregation_id
    join public.role_permissions rp on rp.role_id = ur.role_id
    where ur.congregation_id = target_cong_id
      and ur.user_id = auth.uid()
      and cm.status = 'active'
      and c.status = 'active'
      and rp.permission_id = permission_id
  );
$$;

create or replace function public.is_group_overseer(target_group_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.service_groups sg
    where sg.id = target_group_id
      and sg.overseer_user_id = auth.uid()
      and public.is_congregation_member(sg.congregation_id)
  ) or exists (
    select 1 from public.publishers p
    where p.group_id = target_group_id
      and p.user_id = auth.uid()
      and p.privilege = 'group_overseer'
      and p.is_active = true
      and public.is_congregation_member(p.congregation_id)
  );
$$;

create or replace function public.is_group_overseer_in_congregation(target_group_id uuid, target_congregation_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id)
    and exists (
      select 1 from public.service_groups sg
      where sg.id = target_group_id
        and sg.congregation_id = target_congregation_id
        and public.is_group_overseer(sg.id)
    );
$$;

create or replace function public.can_read_publisher_data(target_congregation_id uuid, target_publisher_id uuid, own_permission text, group_permission text, all_permission text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id) and exists (
    select 1 from public.publishers p
    where p.id = target_publisher_id
      and p.congregation_id = target_congregation_id
      and (
        (p.user_id = auth.uid() and public.has_congregation_permission(target_congregation_id, own_permission))
        or public.has_congregation_permission(target_congregation_id, all_permission)
        or (
          p.group_id is not null
          and public.has_congregation_permission(target_congregation_id, group_permission)
          and public.is_group_overseer_in_congregation(p.group_id, p.congregation_id)
        )
      )
  );
$$;

create or replace function public.can_write_publisher_data(target_congregation_id uuid, target_publisher_id uuid, own_permission text, group_permission text, all_permission text, target_locked boolean)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id) and exists (
    select 1 from public.publishers p
    where p.id = target_publisher_id
      and p.congregation_id = target_congregation_id
      and (
        public.has_congregation_permission(target_congregation_id, all_permission)
        or (
          p.is_active = true
          and not coalesce(target_locked, false)
          and (
            (p.user_id = auth.uid() and public.has_congregation_permission(target_congregation_id, own_permission))
            or (
              p.group_id is not null
              and public.has_congregation_permission(target_congregation_id, group_permission)
              and public.is_group_overseer_in_congregation(p.group_id, p.congregation_id)
            )
          )
        )
      )
  );
$$;

create or replace function public.can_create_publisher(target_congregation_id uuid, target_group_id uuid, target_user_id uuid, target_privilege text, target_service_status text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id) and (
    public.has_congregation_permission(target_congregation_id, 'publishers.manage')
    or (
      target_group_id is not null
      and public.has_congregation_permission(target_congregation_id, 'publishers.write_group')
      and public.is_group_overseer_in_congregation(target_group_id, target_congregation_id)
      and coalesce(target_privilege, 'none') = 'none'
      and coalesce(target_service_status, 'publisher') = 'publisher'
    )
    or (
      target_user_id = auth.uid()
      and target_group_id is null
      and public.has_congregation_permission(target_congregation_id, 'publishers.write_own')
      and coalesce(target_privilege, 'none') = 'none'
      and coalesce(target_service_status, 'publisher') = 'publisher'
    )
  );
$$;

create or replace function public.can_read_group(target_group_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.service_groups sg
    where sg.id = target_group_id
      and public.is_congregation_member(sg.congregation_id)
      and (
        public.has_congregation_permission(sg.congregation_id, 'groups.read_all')
        or (
          public.has_congregation_permission(sg.congregation_id, 'groups.read_own')
          and (sg.overseer_user_id = auth.uid() or public.is_group_overseer_in_congregation(sg.id, sg.congregation_id))
        )
      )
  );
$$;

create or replace function public.can_write_group(target_group_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.service_groups sg
    where sg.id = target_group_id
      and public.is_congregation_member(sg.congregation_id)
      and (
        public.has_congregation_permission(sg.congregation_id, 'groups.manage')
        or (
          public.has_congregation_permission(sg.congregation_id, 'groups.write_own')
          and (sg.overseer_user_id = auth.uid() or public.is_group_overseer_in_congregation(sg.id, sg.congregation_id))
        )
      )
  );
$$;

create or replace function public.is_group_member(target_group_id uuid, target_user_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.service_groups sg
    where sg.id = target_group_id
      and public.is_congregation_member(sg.congregation_id)
      and (
        exists (
          select 1 from public.publishers p
          where p.group_id = sg.id
            and p.user_id = target_user_id
            and p.congregation_id = sg.congregation_id
            and p.is_active = true
        )
        or exists (
          select 1 from public.group_members gm
          join public.publishers p on p.id = gm.publisher_id
          where gm.group_id = sg.id
            and gm.congregation_id = sg.congregation_id
            and p.user_id = target_user_id
            and p.congregation_id = sg.congregation_id
            and p.is_active = true
        )
      )
  );
$$;

create or replace function public.can_read_group_member(target_group_member_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.group_members gm
    join public.publishers p on p.id = gm.publisher_id
    where gm.id = target_group_member_id
      and public.is_congregation_member(gm.congregation_id)
      and p.congregation_id = gm.congregation_id
      and (
        (p.user_id = auth.uid() and public.has_congregation_permission(gm.congregation_id, 'publishers.read_own'))
        or public.has_congregation_permission(gm.congregation_id, 'groups.read_all')
        or (
          public.has_congregation_permission(gm.congregation_id, 'groups.read_own')
          and public.is_group_overseer_in_congregation(gm.group_id, gm.congregation_id)
        )
      )
  );
$$;

create or replace function public.can_read_meeting_assignment(target_assignment_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.meeting_assignments ma
    left join public.publishers p
      on p.user_id = ma.assignee_user_id
      and p.congregation_id = ma.congregation_id
    where ma.id = target_assignment_id
      and public.is_congregation_member(ma.congregation_id)
      and (
        (ma.assignee_user_id = auth.uid() and public.has_congregation_permission(ma.congregation_id, 'tasks.read_own'))
        or public.has_congregation_permission(ma.congregation_id, 'meetings.read')
        or (
          p.id is not null
          and public.has_congregation_permission(ma.congregation_id, 'groups.read_own')
          and public.is_group_overseer_in_congregation(p.group_id, ma.congregation_id)
        )
      )
  );
$$;

create or replace function public.can_create_territory(target_congregation_id uuid, target_assigned_group_id uuid, target_assigned_to_user_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id) and (
    public.has_congregation_permission(target_congregation_id, 'territories.manage')
    or (
      target_assigned_group_id is not null
      and public.has_congregation_permission(target_congregation_id, 'territories.write_group')
      and public.is_group_overseer_in_congregation(target_assigned_group_id, target_congregation_id)
      and (
        target_assigned_to_user_id is null
        or public.is_group_member(target_assigned_group_id, target_assigned_to_user_id)
      )
    )
  );
$$;

create or replace function public.can_create_territory_assignment(target_congregation_id uuid, target_territory_id uuid, target_assignee_user_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id)
    and (target_assignee_user_id is null or public.is_user_congregation_member(target_congregation_id, target_assignee_user_id))
    and exists (
      select 1 from public.territories t
      where t.id = target_territory_id
        and t.congregation_id = target_congregation_id
        and (
          public.has_congregation_permission(target_congregation_id, 'territories.manage')
          or (
            t.assigned_group_id is not null
            and public.has_congregation_permission(target_congregation_id, 'territories.write_group')
            and public.is_group_overseer_in_congregation(t.assigned_group_id, t.congregation_id)
            and public.is_group_member(t.assigned_group_id, target_assignee_user_id)
          )
        )
    );
$$;

create or replace function public.can_read_territory(target_territory_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.territories t
    where t.id = target_territory_id
      and public.is_congregation_member(t.congregation_id)
      and (
        public.has_congregation_permission(t.congregation_id, 'territories.read_all')
        or (t.assigned_to_user_id = auth.uid() and public.has_congregation_permission(t.congregation_id, 'territories.read_own'))
        or exists (
          select 1 from public.territory_assignments ta
          where ta.territory_id = t.id
            and ta.congregation_id = t.congregation_id
            and ta.assignee_user_id = auth.uid()
            and public.has_congregation_permission(t.congregation_id, 'territories.read_own')
        )
        or (
          t.assigned_group_id is not null
          and public.has_congregation_permission(t.congregation_id, 'territories.read_group')
          and public.is_group_overseer_in_congregation(t.assigned_group_id, t.congregation_id)
        )
      )
  );
$$;

create or replace function public.can_write_territory(target_territory_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.territories t
    where t.id = target_territory_id
      and public.is_congregation_member(t.congregation_id)
      and (
        public.has_congregation_permission(t.congregation_id, 'territories.manage')
        or (
          t.assigned_group_id is not null
          and public.has_congregation_permission(t.congregation_id, 'territories.write_group')
          and public.is_group_overseer_in_congregation(t.assigned_group_id, t.congregation_id)
        )
      )
  );
$$;

create or replace function public.can_write_territory_assignment(target_assignment_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.territory_assignments ta
    join public.territories t on t.id = ta.territory_id
    where ta.id = target_assignment_id
      and public.is_congregation_member(ta.congregation_id)
      and t.congregation_id = ta.congregation_id
      and (
        public.has_congregation_permission(ta.congregation_id, 'territories.manage')
        or (
          t.assigned_group_id is not null
          and public.has_congregation_permission(ta.congregation_id, 'territories.write_group')
          and public.is_group_overseer_in_congregation(t.assigned_group_id, t.congregation_id)
        )
        or (ta.assignee_user_id = auth.uid() and public.has_congregation_permission(ta.congregation_id, 'territories.write_own'))
      )
  );
$$;

create or replace function public.can_read_task(target_task_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.tasks t
    where t.id = target_task_id
      and public.is_congregation_member(t.congregation_id)
      and (
        (t.assignee_user_id = auth.uid() and public.has_congregation_permission(t.congregation_id, 'tasks.read_own'))
        or public.has_congregation_permission(t.congregation_id, 'tasks.read_all')
        or (
          t.assignee_user_id is not null
          and public.has_congregation_permission(t.congregation_id, 'tasks.read_group')
          and exists (
            select 1 from public.publishers p
            where p.user_id = t.assignee_user_id
              and p.congregation_id = t.congregation_id
              and public.is_group_overseer_in_congregation(p.group_id, p.congregation_id)
          )
        )
      )
  );
$$;

create or replace function public.can_write_task(target_task_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.tasks t
    where t.id = target_task_id
      and public.is_congregation_member(t.congregation_id)
      and (
        public.has_congregation_permission(t.congregation_id, 'tasks.manage')
        or (t.assignee_user_id = auth.uid() and public.has_congregation_permission(t.congregation_id, 'tasks.write_own'))
        or (
          t.assignee_user_id is not null
          and public.has_congregation_permission(t.congregation_id, 'tasks.write_group')
          and exists (
            select 1 from public.publishers p
            where p.user_id = t.assignee_user_id
              and p.congregation_id = t.congregation_id
              and p.is_active = true
              and public.is_group_overseer_in_congregation(p.group_id, p.congregation_id)
          )
        )
      )
  );
$$;

create or replace function public.can_create_task(target_congregation_id uuid, target_assignee_user_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id)
    and (
      (target_assignee_user_id is null and public.has_congregation_permission(target_congregation_id, 'tasks.manage'))
      or (
        public.is_user_congregation_member(target_congregation_id, target_assignee_user_id)
        and (
          public.has_congregation_permission(target_congregation_id, 'tasks.manage')
          or (target_assignee_user_id = auth.uid() and public.has_congregation_permission(target_congregation_id, 'tasks.write_own'))
          or (
            target_assignee_user_id is not null
            and public.has_congregation_permission(target_congregation_id, 'tasks.write_group')
            and exists (
              select 1 from public.publishers p
              where p.user_id = target_assignee_user_id
                and p.congregation_id = target_congregation_id
                and p.is_active = true
                and public.is_group_overseer_in_congregation(p.group_id, p.congregation_id)
            )
          )
        )
      )
    );
$$;

create or replace function public.can_read_consent(target_consent_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.publisher_consents pc
    join public.publishers p on p.id = pc.publisher_id
    where pc.id = target_consent_id
      and public.is_congregation_member(pc.congregation_id)
      and p.congregation_id = pc.congregation_id
      and (
        (p.user_id = auth.uid() and public.has_congregation_permission(pc.congregation_id, 'consent.read_own'))
        or public.has_congregation_permission(pc.congregation_id, 'consent.read_all')
      )
  );
$$;

create or replace function public.can_write_consent(target_congregation_id uuid, target_publisher_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id) and exists (
    select 1 from public.publishers p
    where p.id = target_publisher_id
      and p.congregation_id = target_congregation_id
      and p.is_active = true
      and (
        public.has_congregation_permission(target_congregation_id, 'consent.manage')
        or (p.user_id = auth.uid() and public.has_congregation_permission(target_congregation_id, 'consent.write_own'))
      )
  );
$$;

create or replace function public.can_read_profile(target_profile_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select target_profile_id = auth.uid()
    or public.is_platform_admin()
    or exists (
      select 1 from public.publishers p
      where p.user_id = target_profile_id
        and public.can_read_publisher_data(p.congregation_id, p.id, 'publishers.read_own', 'publishers.read_group', 'publishers.read_all')
    )
    or exists (
      select 1 from public.congregation_memberships target_cm
      join public.congregation_memberships current_cm
        on current_cm.congregation_id = target_cm.congregation_id
      where target_cm.user_id = target_profile_id
        and current_cm.user_id = auth.uid()
        and target_cm.status = 'active'
        and current_cm.status = 'active'
        and public.has_congregation_permission(target_cm.congregation_id, 'profiles.read_congregation')
    );
$$;

create or replace function public.can_manage_profile(target_profile_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select target_profile_id = auth.uid()
    or public.is_platform_admin()
    or exists (
      select 1 from public.congregation_memberships target_cm
      join public.congregation_memberships current_cm
        on current_cm.congregation_id = target_cm.congregation_id
      where target_cm.user_id = target_profile_id
        and current_cm.user_id = auth.uid()
        and target_cm.status = 'active'
        and current_cm.status = 'active'
        and public.has_congregation_permission(target_cm.congregation_id, 'users.manage_local')
    );
$$;

create or replace function public.can_read_audit(target_congregation_id uuid, target_entity_type text)
returns boolean language sql stable security definer set search_path = '' as $$
  select (
    public.is_platform_admin()
    and target_entity_type in ('profiles', 'user_roles', 'congregation_memberships', 'platform_admins', 'roles', 'permissions', 'role_permissions', 'invitations', 'device_sessions', 'congregations', 'support_requests')
  ) or (
    target_congregation_id is not null
    and public.is_congregation_member(target_congregation_id)
    and public.has_congregation_permission(target_congregation_id, 'audit.read')
  );
$$;

create or replace function public.requires_mfa()
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin() or exists (
    select 1 from public.user_roles ur
    join public.congregation_memberships cm
      on cm.congregation_id = ur.congregation_id and cm.user_id = ur.user_id
    where ur.user_id = auth.uid()
      and cm.status = 'active'
      and ur.role_id in ('COBE', 'GROUP_OVERSEER', 'SERVICE_OVERSEER', 'SECRETARY', 'LOCAL_ADMIN', 'VCM_COORDINATOR', 'TECHNICAL_ADMIN')
  ) or exists (
    select 1 from public.publishers p
    where p.user_id = auth.uid()
      and p.is_active = true
      and (
        p.privilege in ('elder', 'ministerial_servant', 'group_overseer', 'territory_overseer')
        or p.service_status in ('elder', 'ministerial_servant')
      )
  );
$$;

create or replace function public.has_aal2()
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
    and exists (
      select 1 from auth.mfa_factors f
      where f.user_id = auth.uid() and f.status = 'verified'
    );
$$;

create or replace function public.mfa_satisfied()
returns boolean language sql stable security definer set search_path = '' as $$
  select not public.requires_mfa() or public.has_aal2();
$$;

create or replace function public.set_updated_at()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function public.enforce_congregation_integrity()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_new jsonb;
  v_old jsonb;
  v_congregation_id uuid;
begin
  if TG_OP = 'DELETE' then
    if auth.uid() is null then
      return old;
    end if;
    if TG_TABLE_NAME = 'service_reports' then
      if not public.has_congregation_permission(old.congregation_id, 'reports.manage') then
        raise exception 'Seul un responsable autorisé peut supprimer un rapport';
      end if;
      if old.is_locked = true
        and nullif(btrim(coalesce(old.reopen_justification, '')), '') is null
        and nullif(current_setting('app.audit_justification', true), '') is null then
        raise exception 'Une justification est obligatoire pour supprimer un rapport verrouillé';
      end if;
    end if;
    if TG_TABLE_NAME in ('user_roles', 'invitations') and not public.is_platform_admin() then
      if exists (
        select 1 from public.roles r
        where r.id = old.role_id
          and (r.is_platform_scope = true or r.id in ('LOCAL_ADMIN', 'COBE'))
      ) then
        raise exception 'Seul un administrateur technique peut supprimer ce rôle élevé';
      end if;
    end if;
    return old;
  end if;
  if auth.uid() is null then
    return new;
  end if;
  v_new := to_jsonb(new);
  if TG_OP = 'UPDATE' then
    v_old := to_jsonb(old);
  end if;
  v_congregation_id := (v_new->>'congregation_id')::uuid;
  if TG_OP = 'UPDATE' and v_congregation_id is distinct from (v_old->>'congregation_id')::uuid then
    if TG_TABLE_NAME in ('user_roles', 'congregation_memberships', 'invitations') then
      if not public.is_platform_admin() then
        raise exception 'Seul un administrateur technique peut changer la congrégation';
      end if;
    else
      raise exception 'La congrégation d’une donnée ne peut pas être modifiée';
    end if;
  end if;
  if v_congregation_id is null then
    return new;
  end if;
  if TG_TABLE_NAME = 'publishers' then
    if (v_new->>'group_id')::uuid is not null and not exists (
      select 1 from public.service_groups sg
      where sg.id = (v_new->>'group_id')::uuid and sg.congregation_id = v_congregation_id
    ) then
      raise exception 'Le groupe appartient à une autre congrégation';
    end if;
    if (v_new->>'user_id')::uuid is not null and not public.is_user_congregation_member(v_congregation_id, (v_new->>'user_id')::uuid) then
      raise exception 'L’utilisateur n’appartient pas à cette congrégation';
    end if;
  elsif TG_TABLE_NAME = 'service_groups' then
    if (v_new->>'overseer_user_id')::uuid is not null and not public.is_user_congregation_member(v_congregation_id, (v_new->>'overseer_user_id')::uuid) then
      raise exception 'Le surveillant de groupe n’appartient pas à cette congrégation';
    end if;
    if (v_new->>'assistant_user_id')::uuid is not null and not public.is_user_congregation_member(v_congregation_id, (v_new->>'assistant_user_id')::uuid) then
      raise exception 'L’assistant n’appartient pas à cette congrégation';
    end if;
  elsif TG_TABLE_NAME = 'group_members' then
    if not exists (select 1 from public.service_groups sg where sg.id = (v_new->>'group_id')::uuid and sg.congregation_id = v_congregation_id)
      or not exists (select 1 from public.publishers p where p.id = (v_new->>'publisher_id')::uuid and p.congregation_id = v_congregation_id) then
      raise exception 'Le groupe et le proclamateur doivent appartenir à la même congrégation';
    end if;
  elsif TG_TABLE_NAME in ('service_reports', 'pioneer_records', 'publisher_consents') then
    if not exists (select 1 from public.publishers p where p.id = (v_new->>'publisher_id')::uuid and p.congregation_id = v_congregation_id) then
      raise exception 'Le proclamateur appartient à une autre congrégation';
    end if;
    if TG_TABLE_NAME = 'publisher_consents' and (v_new->>'captured_by')::uuid is not null and not public.is_user_congregation_member(v_congregation_id, (v_new->>'captured_by')::uuid) then
      raise exception 'La personne ayant recueilli le consentement n’appartient pas à cette congrégation';
    end if;
  elsif TG_TABLE_NAME = 'territories' then
    if (v_new->>'assigned_group_id')::uuid is not null and not exists (
      select 1 from public.service_groups sg where sg.id = (v_new->>'assigned_group_id')::uuid and sg.congregation_id = v_congregation_id
    ) then
      raise exception 'Le groupe assigné appartient à une autre congrégation';
    end if;
    if (v_new->>'assigned_to_user_id')::uuid is not null and not public.is_user_congregation_member(v_congregation_id, (v_new->>'assigned_to_user_id')::uuid) then
      raise exception 'Le territoire assigné n’appartient pas à cette congrégation';
    end if;
  elsif TG_TABLE_NAME = 'territory_assignments' then
    if not exists (select 1 from public.territories t where t.id = (v_new->>'territory_id')::uuid and t.congregation_id = v_congregation_id) then
      raise exception 'Le territoire appartient à une autre congrégation';
    end if;
    if (v_new->>'assignee_user_id')::uuid is not null and not public.is_user_congregation_member(v_congregation_id, (v_new->>'assignee_user_id')::uuid) then
      raise exception 'L’assignataire n’appartient pas à cette congrégation';
    end if;
  elsif TG_TABLE_NAME = 'group_visits' then
    if not exists (select 1 from public.service_groups sg where sg.id = (v_new->>'group_id')::uuid and sg.congregation_id = v_congregation_id) then
      raise exception 'Le groupe de visite appartient à une autre congrégation';
    end if;
  elsif TG_TABLE_NAME = 'tasks' then
    if (v_new->>'assignee_user_id')::uuid is not null and not public.is_user_congregation_member(v_congregation_id, (v_new->>'assignee_user_id')::uuid) then
      raise exception 'L’assignataire de la tâche n’appartient pas à cette congrégation';
    end if;
  elsif TG_TABLE_NAME = 'meeting_assignments' then
    if not exists (select 1 from public.weekly_programs wp where wp.id = (v_new->>'program_id')::uuid and wp.congregation_id = v_congregation_id) then
      raise exception 'Le programme appartient à une autre congrégation';
    end if;
    if (v_new->>'assignee_user_id')::uuid is not null and not public.is_user_congregation_member(v_congregation_id, (v_new->>'assignee_user_id')::uuid) then
      raise exception 'L’assignataire de la réunion n’appartient pas à cette congrégation';
    end if;
  elsif TG_TABLE_NAME = 'user_roles' then
    if not public.is_user_congregation_member(v_congregation_id, (v_new->>'user_id')::uuid) then
      raise exception 'L’utilisateur n’appartient pas à cette congrégation';
    end if;
    if not public.is_platform_admin() and exists (
      select 1 from public.roles r
      where r.id = v_new->>'role_id'
        and (r.is_platform_scope = true or r.id in ('LOCAL_ADMIN', 'COBE'))
    ) then
      raise exception 'Seul un administrateur technique peut attribuer ce rôle élevé';
    end if;
  elsif TG_TABLE_NAME = 'invitations' then
    if not public.is_platform_admin() and exists (
      select 1 from public.roles r
      where r.id = v_new->>'role_id'
        and (r.is_platform_scope = true or r.id in ('LOCAL_ADMIN', 'COBE'))
    ) then
      raise exception 'Seul un administrateur technique peut inviter pour ce rôle élevé';
    end if;
  elsif TG_TABLE_NAME = 'documents' then
    if (v_new->>'uploaded_by')::uuid is not null and not public.is_user_congregation_member(v_congregation_id, (v_new->>'uploaded_by')::uuid) then
      raise exception 'L’utilisateur du document n’appartient pas à cette congrégation';
    end if;
  elsif TG_TABLE_NAME = 'notifications' then
    if (v_new->>'user_id')::uuid is not null and not public.is_user_congregation_member(v_congregation_id, (v_new->>'user_id')::uuid) then
      raise exception 'Le destinataire de la notification n’appartient pas à cette congrégation';
    end if;
  elsif TG_TABLE_NAME = 'sync_operations' then
    if (v_new->>'user_id')::uuid is not null and not public.is_user_congregation_member(v_congregation_id, (v_new->>'user_id')::uuid) then
      raise exception 'L’opération de synchronisation appartient à une autre congrégation';
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.enforce_sensitive_field_security()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_old jsonb;
  v_new jsonb;
  v_congregation_id uuid;
begin
  if TG_OP = 'DELETE' then
    return old;
  end if;
  if auth.uid() is null then
    return new;
  end if;
  v_new := to_jsonb(new);
  if TG_OP = 'UPDATE' then
    v_old := to_jsonb(old);
  end if;
  v_congregation_id := coalesce((v_new->>'congregation_id')::uuid, (v_old->>'congregation_id')::uuid);
  if TG_TABLE_NAME = 'profiles' then
    if TG_OP = 'UPDATE' and (
      (v_new->>'id')::uuid is distinct from (v_old->>'id')::uuid
      or ((v_new->>'email') is distinct from (v_old->>'email') and not public.is_platform_admin())
    ) then
      raise exception 'L’identifiant ou l’e-mail du profil ne peut pas être modifié ainsi';
    end if;
  elsif TG_TABLE_NAME = 'publishers' then
    if TG_OP = 'INSERT' and not public.has_congregation_permission(v_congregation_id, 'publishers.manage') then
      if coalesce(v_new->>'privilege', 'none') <> 'none' or coalesce(v_new->>'service_status', 'publisher') <> 'publisher' then
        raise exception 'Seul un responsable autorisé peut créer un profil élevé';
      end if;
    elsif TG_OP = 'UPDATE' and not public.has_congregation_permission(v_congregation_id, 'publishers.manage') then
      if (v_new->>'congregation_id')::uuid is distinct from (v_old->>'congregation_id')::uuid
        or (v_new->>'user_id')::uuid is distinct from (v_old->>'user_id')::uuid
        or (v_new->>'group_id')::uuid is distinct from (v_old->>'group_id')::uuid
        or (v_new->>'privilege') is distinct from (v_old->>'privilege')
        or (v_new->>'service_status') is distinct from (v_old->>'service_status')
        or (v_new->>'is_active')::boolean is distinct from (v_old->>'is_active')::boolean then
        raise exception 'Seul un responsable autorisé peut modifier ces champs de proclamateur';
      end if;
    end if;
  elsif TG_TABLE_NAME = 'service_groups' then
    if TG_OP = 'UPDATE' and not public.has_congregation_permission(v_congregation_id, 'groups.manage') then
      if (v_new->>'congregation_id')::uuid is distinct from (v_old->>'congregation_id')::uuid
        or (v_new->>'overseer_user_id')::uuid is distinct from (v_old->>'overseer_user_id')::uuid
        or (v_new->>'assistant_user_id')::uuid is distinct from (v_old->>'assistant_user_id')::uuid
        or (v_new->>'overseer_name') is distinct from (v_old->>'overseer_name') then
        raise exception 'Seul un responsable autorisé peut modifier l’encadrement du groupe';
      end if;
    end if;
  elsif TG_TABLE_NAME = 'service_reports' then
    if TG_OP = 'INSERT' and not public.has_congregation_permission(v_congregation_id, 'reports.manage') then
      if coalesce((v_new->>'is_locked')::boolean, false) or (v_new->>'locked_by')::uuid is not null or (v_new->>'locked_at')::timestamptz is not null then
        raise exception 'Seul un responsable autorisé peut verrouiller un rapport';
      end if;
    elsif TG_OP = 'UPDATE' then
      if not public.has_congregation_permission(v_congregation_id, 'reports.manage') and (
        (v_new->>'congregation_id')::uuid is distinct from (v_old->>'congregation_id')::uuid
        or (v_new->>'publisher_id')::uuid is distinct from (v_old->>'publisher_id')::uuid
        or (v_new->>'is_locked')::boolean is distinct from (v_old->>'is_locked')::boolean
        or (v_new->>'locked_by')::uuid is distinct from (v_old->>'locked_by')::uuid
        or (v_new->>'locked_at')::timestamptz is distinct from (v_old->>'locked_at')::timestamptz
        or (v_new->>'reopen_justification') is distinct from (v_old->>'reopen_justification')
      ) then
        raise exception 'Seul un responsable autorisé peut modifier ces champs de rapport';
      end if;
      if (v_old->>'is_locked')::boolean = true and nullif(btrim(coalesce(v_new->>'reopen_justification', '')), '') is null then
        raise exception 'Une justification est obligatoire pour modifier un rapport verrouillé';
      end if;
    end if;
  elsif TG_TABLE_NAME = 'territories' then
    if TG_OP = 'UPDATE' and not public.has_congregation_permission(v_congregation_id, 'territories.manage') then
      if (v_new->>'congregation_id')::uuid is distinct from (v_old->>'congregation_id')::uuid
        or (v_new->>'assigned_to_user_id')::uuid is distinct from (v_old->>'assigned_to_user_id')::uuid
        or (v_new->>'assigned_group_id')::uuid is distinct from (v_old->>'assigned_group_id')::uuid
        or (v_new->>'assigned_to_name') is distinct from (v_old->>'assigned_to_name') then
        raise exception 'Seul un responsable autorisé peut réaffecter un territoire';
      end if;
    end if;
  elsif TG_TABLE_NAME = 'territory_assignments' then
    if TG_OP = 'UPDATE' and not public.has_congregation_permission(v_congregation_id, 'territories.manage') then
      if (v_new->>'congregation_id')::uuid is distinct from (v_old->>'congregation_id')::uuid
        or (v_new->>'territory_id')::uuid is distinct from (v_old->>'territory_id')::uuid
        or (v_new->>'assignee_user_id')::uuid is distinct from (v_old->>'assignee_user_id')::uuid
        or (v_new->>'assignee_name') is distinct from (v_old->>'assignee_name')
        or (v_new->>'assigned_date')::date is distinct from (v_old->>'assigned_date')::date then
        raise exception 'Seul un responsable autorisé peut modifier l’affectation d’un territoire';
      end if;
    end if;
  elsif TG_TABLE_NAME = 'tasks' then
    if TG_OP = 'UPDATE' and not public.has_congregation_permission(v_congregation_id, 'tasks.manage') then
      if (v_new->>'congregation_id')::uuid is distinct from (v_old->>'congregation_id')::uuid
        or (v_new->>'assignee_user_id')::uuid is distinct from (v_old->>'assignee_user_id')::uuid
        or (v_new->>'assignee_name') is distinct from (v_old->>'assignee_name') then
        raise exception 'Seul un responsable autorisé peut réassigner une tâche';
      end if;
    end if;
  elsif TG_TABLE_NAME = 'publisher_consents' then
    if TG_OP = 'INSERT' then
      new.captured_by := coalesce(new.captured_by, auth.uid());
      v_new := to_jsonb(new);
    end if;
    if not public.has_congregation_permission(v_congregation_id, 'consent.manage') then
      if TG_OP = 'INSERT' and (v_new->>'captured_by')::uuid is distinct from auth.uid() then
        raise exception 'Vous ne pouvez pas enregistrer le consentement au nom d’une autre personne';
      elsif TG_OP = 'UPDATE' and (
        (v_new->>'congregation_id')::uuid is distinct from (v_old->>'congregation_id')::uuid
        or (v_new->>'publisher_id')::uuid is distinct from (v_old->>'publisher_id')::uuid
        or (v_new->>'form_code') is distinct from (v_old->>'form_code')
        or (v_new->>'form_version') is distinct from (v_old->>'form_version')
        or (v_new->>'captured_by')::uuid is distinct from (v_old->>'captured_by')::uuid
        or (v_new->>'captured_at')::timestamptz is distinct from (v_old->>'captured_at')::timestamptz
      ) then
        raise exception 'Seul un responsable autorisé peut modifier ces champs de consentement';
      end if;
    end if;
  elsif TG_TABLE_NAME = 'notifications' then
    if TG_OP = 'UPDATE' and not public.has_congregation_permission(v_congregation_id, 'notifications.manage') then
      if (v_new->>'congregation_id')::uuid is distinct from (v_old->>'congregation_id')::uuid
        or (v_new->>'user_id')::uuid is distinct from (v_old->>'user_id')::uuid
        or (v_new->>'category') is distinct from (v_old->>'category')
        or (v_new->>'title') is distinct from (v_old->>'title')
        or (v_new->>'body') is distinct from (v_old->>'body')
        or (v_new->>'created_at')::timestamptz is distinct from (v_old->>'created_at')::timestamptz then
        raise exception 'Seul un responsable autorisé peut modifier une notification';
      end if;
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.audit_sensitive_change()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_old jsonb;
  v_new jsonb;
  v_congregation_id uuid;
  v_entity_id text;
  v_actor_name text;
  v_changed_fields text[];
  v_congregation_ids uuid[];
  v_user_id uuid;
begin
  if TG_OP = 'INSERT' then
    v_new := to_jsonb(new);
  elsif TG_OP = 'UPDATE' then
    v_old := to_jsonb(old);
    v_new := to_jsonb(new);
  else
    v_old := to_jsonb(old);
  end if;
  v_congregation_id := coalesce((v_new->>'congregation_id')::uuid, (v_old->>'congregation_id')::uuid);
  if TG_TABLE_NAME in ('profiles', 'device_sessions') then
    if TG_TABLE_NAME = 'profiles' then
      v_user_id := coalesce((v_new->>'id')::uuid, (v_old->>'id')::uuid);
    else
      v_user_id := coalesce((v_new->>'user_id')::uuid, (v_old->>'user_id')::uuid);
    end if;
    select array_agg(cm.congregation_id) into v_congregation_ids
from (
      select distinct cm.congregation_id
      from public.congregation_memberships cm
      where cm.user_id = v_user_id
    ) cm;
    if v_congregation_ids is null then
      v_congregation_ids := array[null]::uuid[];
    end if;
  else
    v_congregation_ids := array[v_congregation_id];
  end if;
  v_entity_id := coalesce(v_new->>'id', v_old->>'id');
  v_actor_name := coalesce(
    (select p.full_name from public.profiles p where p.id = auth.uid()),
    auth.jwt() ->> 'email',
    'system'
  );
  select coalesce(array_agg(k.key order by k.key), '{}'::text[]) into v_changed_fields
from (
    select j.key from jsonb_object_keys(coalesce(v_old, '{}'::jsonb)) as j(key)
    union
    select j.key from jsonb_object_keys(coalesce(v_new, '{}'::jsonb)) as j(key)
  ) k(key)
  where coalesce(v_old->k.key, 'null'::jsonb) is distinct from coalesce(v_new->k.key, 'null'::jsonb);
  foreach v_congregation_id in array v_congregation_ids loop
    insert into public.audit_logs (
      congregation_id, actor_user_id, actor_name, action, entity_type, entity_id,
      justification, metadata, old_values, new_values, changed_fields
    ) values (
      v_congregation_id,
      auth.uid(),
      v_actor_name,
      lower(TG_OP),
      TG_TABLE_NAME,
      v_entity_id,
      nullif(current_setting('app.audit_justification', true), ''),
      jsonb_build_object('changed_fields', v_changed_fields),
      v_old,
      v_new,
      v_changed_fields
    );
  end loop;
  if TG_OP = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

create or replace function public.prevent_audit_log_mutation()
returns trigger language plpgsql as $$
begin
  raise exception 'Les journaux d’audit sont en ajout seul';
end;
$$;

do $$
declare
  r record;
begin
  for r in select unnest(array[
    'congregation_memberships', 'user_roles', 'invitations', 'meeting_agendas',
    'meeting_decisions', 'weekly_programs', 'meeting_assignments', 'service_groups',
    'publishers', 'group_members', 'service_reports', 'pioneer_records', 'group_visits',
    'territories', 'territory_assignments', 'calendar_events', 'tasks', 'notifications',
    'documents', 'sync_operations', 'data_versions', 'publisher_consents'
  ]) as table_name loop
    execute format('drop trigger if exists congregation_integrity on public.%I', r.table_name);
    execute format('create trigger congregation_integrity before insert or update on public.%I for each row execute function public.enforce_congregation_integrity()', r.table_name);
  end loop;
end;
$$;

do $$
declare
  r record;
begin
  for r in select unnest(array[
    'profiles', 'publishers', 'service_groups', 'service_reports', 'territories',
    'territory_assignments', 'tasks', 'publisher_consents', 'notifications'
  ]) as table_name loop
    execute format('drop trigger if exists sensitive_field_security on public.%I', r.table_name);
    execute format('create trigger sensitive_field_security before insert or update on public.%I for each row execute function public.enforce_sensitive_field_security()', r.table_name);
  end loop;
end;
$$;

do $$
declare
  r record;
begin
  for r in select unnest(array[
    'platform_admins', 'congregations', 'profiles', 'roles', 'permissions', 'role_permissions',
    'congregation_memberships', 'user_roles', 'invitations', 'meeting_agendas',
    'meeting_decisions', 'weekly_programs', 'meeting_assignments', 'service_groups',
    'publishers', 'group_members', 'service_reports', 'pioneer_records', 'group_visits',
    'territories', 'territory_assignments', 'calendar_events', 'tasks', 'notifications',
    'documents', 'sync_operations', 'device_sessions', 'data_versions', 'publisher_consents',
    'support_requests'
  ]) as table_name loop
    execute format('drop trigger if exists audit_sensitive_change on public.%I', r.table_name);
    execute format('create trigger audit_sensitive_change after insert or update or delete on public.%I for each row execute function public.audit_sensitive_change()', r.table_name);
  end loop;
end;
$$;

drop trigger if exists prevent_audit_log_mutation on public.audit_logs;
create trigger prevent_audit_log_mutation
before update or delete on public.audit_logs
for each row execute function public.prevent_audit_log_mutation();

drop trigger if exists set_publisher_consents_updated_at on public.publisher_consents;
create trigger set_publisher_consents_updated_at
before update on public.publisher_consents
for each row execute function public.set_updated_at();

do $$
declare
  r record;
begin
  for r in select p.oid::regprocedure as signature
from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public'
    and p.proname in (
      'is_platform_admin', 'is_congregation_member', 'has_congregation_role',
      'is_user_congregation_member', 'has_congregation_permission', 'is_group_overseer',
      'is_group_overseer_in_congregation', 'is_group_member',
      'can_read_publisher_data', 'can_write_publisher_data', 'can_create_publisher',
      'can_read_group', 'can_write_group', 'can_read_group_member',
      'can_read_meeting_assignment', 'can_read_territory', 'can_write_territory',
      'can_create_territory', 'can_create_territory_assignment',
      'can_write_territory_assignment', 'can_read_task', 'can_write_task', 'can_create_task',
      'can_read_consent', 'can_write_consent', 'can_read_profile', 'can_manage_profile',
      'can_read_audit', 'requires_mfa', 'has_aal2', 'mfa_satisfied'
    ) loop
    execute format('revoke all on function %s from public', r.signature);
    execute format('grant execute on function %s to authenticated, service_role', r.signature);
  end loop;
end;
$$;
do $$
declare
  r record;
begin
  for r in
    select p.polname, c.relname
from pg_policy p
    join pg_class c on c.oid = p.polrelid
    join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public'
    and c.relname in (
      'platform_admins', 'congregations', 'profiles', 'roles', 'permissions',
      'role_permissions', 'congregation_memberships', 'user_roles', 'invitations',
      'meeting_agendas', 'meeting_decisions', 'weekly_programs', 'meeting_assignments',
      'service_groups', 'publishers', 'group_members', 'service_reports',
      'pioneer_records', 'group_visits', 'territories', 'territory_assignments',
      'calendar_events', 'tasks', 'notifications', 'documents', 'audit_logs',
      'sync_operations', 'device_sessions', 'data_versions', 'support_requests',
      'publisher_consents'
    )
  loop
    execute format('drop policy if exists %I on public.%I', r.polname, r.relname);
  end loop;
end;
$$;

do $$
declare
  r record;
begin
  for r in select unnest(array[
    'platform_admins', 'congregations', 'profiles', 'roles', 'permissions',
    'role_permissions', 'congregation_memberships', 'user_roles', 'invitations',
    'meeting_agendas', 'meeting_decisions', 'weekly_programs', 'meeting_assignments',
    'service_groups', 'publishers', 'group_members', 'service_reports',
    'pioneer_records', 'group_visits', 'territories', 'territory_assignments',
    'calendar_events', 'tasks', 'notifications', 'documents', 'audit_logs',
    'sync_operations', 'device_sessions', 'data_versions', 'support_requests',
    'publisher_consents'
  ]) as table_name loop
    execute format('alter table public.%I enable row level security', r.table_name);
    execute format('revoke all on public.%I from anon', r.table_name);
  end loop;
end;
$$;

do $$
declare
  r record;
begin
  for r in select unnest(array[
    'profiles', 'roles', 'permissions', 'role_permissions',
    'congregation_memberships', 'user_roles', 'invitations',
    'meeting_agendas', 'meeting_decisions', 'weekly_programs', 'meeting_assignments',
    'service_groups', 'publishers', 'group_members', 'service_reports',
    'pioneer_records', 'group_visits', 'territories', 'territory_assignments',
    'calendar_events', 'tasks', 'notifications', 'documents', 'sync_operations',
    'publisher_consents'
  ]) as table_name loop
    execute format('grant select, insert, update, delete on public.%I to authenticated', r.table_name);
  end loop;
end;
$$;

revoke insert, update, delete on public.platform_admins, public.congregations from authenticated;
grant select on public.platform_admins, public.congregations to authenticated;

revoke all on public.audit_logs from authenticated, service_role;
grant select on public.audit_logs to authenticated, service_role;

revoke insert, update, delete on public.data_versions from authenticated;
grant select on public.data_versions to authenticated;

revoke insert, delete on public.device_sessions from authenticated;
grant select, update on public.device_sessions to authenticated;

revoke insert, update, delete on public.sync_operations from authenticated;
grant select on public.sync_operations to authenticated;

revoke delete on public.support_requests from authenticated;
grant insert, select, update on public.support_requests to authenticated;

do $$
declare
  r record;
begin
  for r in select unnest(array[
    'meeting_agendas', 'meeting_decisions', 'weekly_programs', 'meeting_assignments',
    'service_groups', 'publishers', 'group_members', 'service_reports',
    'pioneer_records', 'group_visits', 'territories', 'territory_assignments',
    'calendar_events', 'tasks', 'notifications', 'documents', 'data_versions',
    'publisher_consents'
  ]) as table_name loop
    execute format(
      'create policy congregation_isolation on public.%I as restrictive for all to authenticated using (public.is_congregation_member(congregation_id)) with check (public.is_congregation_member(congregation_id))',
      r.table_name
    );
  end loop;
end;
$$;

create policy user_management_isolation on public.congregation_memberships as restrictive for all to authenticated
using (public.is_platform_admin() or public.is_congregation_member(congregation_id) or user_id = auth.uid())
with check (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'));

create policy user_management_isolation on public.user_roles as restrictive for all to authenticated
using (public.is_platform_admin() or public.is_congregation_member(congregation_id) or user_id = auth.uid())
with check (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'));

create policy user_management_isolation on public.invitations as restrictive for all to authenticated
using (
  public.is_platform_admin()
  or public.is_congregation_member(congregation_id)
  or lower(email) = lower(coalesce(auth.jwt() ->> 'email', ''))
)
with check (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'));

create policy profiles_select on public.profiles for select to authenticated
using (public.can_read_profile(id));

create policy profiles_insert on public.profiles for insert to authenticated
with check (id = auth.uid() or public.is_platform_admin());

create policy profiles_update on public.profiles for update to authenticated
using (public.can_manage_profile(id))
with check (public.can_manage_profile(id));

create policy profiles_delete on public.profiles for delete to authenticated
using (public.is_platform_admin());

create policy roles_select on public.roles for select to authenticated using (true);
create policy roles_insert on public.roles for insert to authenticated with check (public.is_platform_admin());
create policy roles_update on public.roles for update to authenticated
using (public.is_platform_admin()) with check (public.is_platform_admin());
create policy roles_delete on public.roles for delete to authenticated using (public.is_platform_admin());

create policy permissions_select on public.permissions for select to authenticated using (true);
create policy permissions_insert on public.permissions for insert to authenticated with check (public.is_platform_admin());
create policy permissions_update on public.permissions for update to authenticated
using (public.is_platform_admin()) with check (public.is_platform_admin());
create policy permissions_delete on public.permissions for delete to authenticated using (public.is_platform_admin());

create policy role_permissions_select on public.role_permissions for select to authenticated using (true);
create policy role_permissions_insert on public.role_permissions for insert to authenticated with check (public.is_platform_admin());
create policy role_permissions_update on public.role_permissions for update to authenticated
using (public.is_platform_admin()) with check (public.is_platform_admin());
create policy role_permissions_delete on public.role_permissions for delete to authenticated using (public.is_platform_admin());

create policy platform_admins_select on public.platform_admins for select to authenticated
using (user_id = auth.uid() or public.is_platform_admin());

create policy congregations_select on public.congregations for select to authenticated
using (public.is_platform_admin() or public.is_congregation_member(id));

create policy memberships_select on public.congregation_memberships for select to authenticated
using (
  user_id = auth.uid()
  or public.is_platform_admin()
  or public.has_congregation_permission(congregation_id, 'users.manage_local')
);
create policy memberships_insert on public.congregation_memberships for insert to authenticated
with check (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'));
create policy memberships_update on public.congregation_memberships for update to authenticated
using (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'))
with check (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'));
create policy memberships_delete on public.congregation_memberships for delete to authenticated
using (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'));

create policy user_roles_select on public.user_roles for select to authenticated
using (
  user_id = auth.uid()
  or public.is_platform_admin()
  or public.has_congregation_permission(congregation_id, 'users.manage_local')
);
create policy user_roles_insert on public.user_roles for insert to authenticated
with check (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'));
create policy user_roles_update on public.user_roles for update to authenticated
using (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'))
with check (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'));
create policy user_roles_delete on public.user_roles for delete to authenticated
using (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'));

create policy invitations_select on public.invitations for select to authenticated
using (
  public.is_platform_admin()
  or public.has_congregation_permission(congregation_id, 'users.manage_local')
  or lower(email) = lower(coalesce(auth.jwt() ->> 'email', ''))
);
create policy invitations_insert on public.invitations for insert to authenticated
with check (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'));
create policy invitations_update on public.invitations for update to authenticated
using (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'))
with check (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'));
create policy invitations_delete on public.invitations for delete to authenticated
using (public.is_platform_admin() or public.has_congregation_permission(congregation_id, 'users.manage_local'));

create policy meeting_agendas_select on public.meeting_agendas for select to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.read'));
create policy meeting_agendas_insert on public.meeting_agendas for insert to authenticated
with check (public.is_congregation_member(congregation_id) and public.has_congregation_permission(congregation_id, 'meetings.manage'));
create policy meeting_agendas_update on public.meeting_agendas for update to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.manage'))
with check (public.has_congregation_permission(congregation_id, 'meetings.manage'));
create policy meeting_agendas_delete on public.meeting_agendas for delete to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.manage'));

create policy meeting_decisions_select on public.meeting_decisions for select to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.read'));
create policy meeting_decisions_insert on public.meeting_decisions for insert to authenticated
with check (public.is_congregation_member(congregation_id) and public.has_congregation_permission(congregation_id, 'meetings.manage'));
create policy meeting_decisions_update on public.meeting_decisions for update to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.manage'))
with check (public.has_congregation_permission(congregation_id, 'meetings.manage'));
create policy meeting_decisions_delete on public.meeting_decisions for delete to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.manage'));

create policy weekly_programs_select on public.weekly_programs for select to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.read'));
create policy weekly_programs_insert on public.weekly_programs for insert to authenticated
with check (public.is_congregation_member(congregation_id) and public.has_congregation_permission(congregation_id, 'meetings.manage'));
create policy weekly_programs_update on public.weekly_programs for update to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.manage'))
with check (public.has_congregation_permission(congregation_id, 'meetings.manage'));
create policy weekly_programs_delete on public.weekly_programs for delete to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.manage'));

create policy calendar_events_select on public.calendar_events for select to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.read'));
create policy calendar_events_insert on public.calendar_events for insert to authenticated
with check (public.is_congregation_member(congregation_id) and public.has_congregation_permission(congregation_id, 'meetings.manage'));
create policy calendar_events_update on public.calendar_events for update to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.manage'))
with check (public.has_congregation_permission(congregation_id, 'meetings.manage'));
create policy calendar_events_delete on public.calendar_events for delete to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.manage'));

create policy meeting_assignments_select on public.meeting_assignments for select to authenticated
using (public.can_read_meeting_assignment(id));
create policy meeting_assignments_insert on public.meeting_assignments for insert to authenticated
with check (public.is_congregation_member(congregation_id) and public.has_congregation_permission(congregation_id, 'meetings.manage'));
create policy meeting_assignments_update on public.meeting_assignments for update to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.manage'))
with check (public.has_congregation_permission(congregation_id, 'meetings.manage'));
create policy meeting_assignments_delete on public.meeting_assignments for delete to authenticated
using (public.has_congregation_permission(congregation_id, 'meetings.manage'));

create policy service_groups_select on public.service_groups for select to authenticated
using (public.can_read_group(id));
create policy service_groups_insert on public.service_groups for insert to authenticated
with check (public.is_congregation_member(congregation_id) and public.has_congregation_permission(congregation_id, 'groups.manage'));
create policy service_groups_update on public.service_groups for update to authenticated
using (public.can_write_group(id)) with check (public.can_write_group(id));
create policy service_groups_delete on public.service_groups for delete to authenticated
using (public.has_congregation_permission(congregation_id, 'groups.manage'));

create policy publishers_select on public.publishers for select to authenticated
using (public.can_read_publisher_data(congregation_id, id, 'publishers.read_own', 'publishers.read_group', 'publishers.read_all'));
create policy publishers_insert on public.publishers for insert to authenticated
with check (public.can_create_publisher(congregation_id, group_id, user_id, privilege, service_status));
create policy publishers_update on public.publishers for update to authenticated
using (public.can_write_publisher_data(congregation_id, id, 'publishers.write_own', 'publishers.write_group', 'publishers.manage', false))
with check (public.can_write_publisher_data(congregation_id, id, 'publishers.write_own', 'publishers.write_group', 'publishers.manage', false));
create policy publishers_delete on public.publishers for delete to authenticated
using (public.has_congregation_permission(congregation_id, 'publishers.manage'));

create policy group_members_select on public.group_members for select to authenticated
using (public.can_read_group_member(id));
create policy group_members_insert on public.group_members for insert to authenticated
with check (public.can_write_group(group_id));
create policy group_members_update on public.group_members for update to authenticated
using (public.can_write_group(group_id)) with check (public.can_write_group(group_id));
create policy group_members_delete on public.group_members for delete to authenticated
using (public.can_write_group(group_id));

create policy service_reports_select on public.service_reports for select to authenticated
using (public.can_read_publisher_data(congregation_id, publisher_id, 'reports.read_own', 'reports.read_group', 'reports.read_all'));
create policy service_reports_insert on public.service_reports for insert to authenticated
with check (public.can_write_publisher_data(congregation_id, publisher_id, 'reports.write_own', 'reports.write_group', 'reports.manage', coalesce(is_locked, false)));
create policy service_reports_update on public.service_reports for update to authenticated
using (public.can_write_publisher_data(congregation_id, publisher_id, 'reports.write_own', 'reports.write_group', 'reports.manage', coalesce(is_locked, false)))
with check (public.can_write_publisher_data(congregation_id, publisher_id, 'reports.write_own', 'reports.write_group', 'reports.manage', coalesce(is_locked, false)));
create policy service_reports_delete on public.service_reports for delete to authenticated
using (public.has_congregation_permission(congregation_id, 'reports.manage'));

create policy pioneer_records_select on public.pioneer_records for select to authenticated
using (public.can_read_publisher_data(congregation_id, publisher_id, 'pioneer.read_own', 'pioneer.read_group', 'pioneer.read_all'));
create policy pioneer_records_insert on public.pioneer_records for insert to authenticated
with check (public.can_write_publisher_data(congregation_id, publisher_id, 'pioneer.write_own', 'pioneer.write_group', 'pioneer.manage', false));
create policy pioneer_records_update on public.pioneer_records for update to authenticated
using (public.can_write_publisher_data(congregation_id, publisher_id, 'pioneer.write_own', 'pioneer.write_group', 'pioneer.manage', false))
with check (public.can_write_publisher_data(congregation_id, publisher_id, 'pioneer.write_own', 'pioneer.write_group', 'pioneer.manage', false));
create policy pioneer_records_delete on public.pioneer_records for delete to authenticated
using (public.has_congregation_permission(congregation_id, 'pioneer.manage'));

create policy group_visits_select on public.group_visits for select to authenticated
using (public.can_read_group(group_id));
create policy group_visits_insert on public.group_visits for insert to authenticated
with check (public.is_congregation_member(congregation_id) and (public.can_write_group(group_id) or public.has_congregation_permission(congregation_id, 'visits.manage')));
create policy group_visits_update on public.group_visits for update to authenticated
using (public.can_write_group(group_id) or public.has_congregation_permission(congregation_id, 'visits.manage'))
with check (public.can_write_group(group_id) or public.has_congregation_permission(congregation_id, 'visits.manage'));
create policy group_visits_delete on public.group_visits for delete to authenticated
using (public.can_write_group(group_id) or public.has_congregation_permission(congregation_id, 'visits.manage'));

create policy territories_select on public.territories for select to authenticated
using (public.can_read_territory(id));
create policy territories_insert on public.territories for insert to authenticated
with check (public.can_create_territory(congregation_id, assigned_group_id, assigned_to_user_id));
create policy territories_update on public.territories for update to authenticated
using (public.can_write_territory(id)) with check (public.can_write_territory(id));
create policy territories_delete on public.territories for delete to authenticated
using (public.has_congregation_permission(congregation_id, 'territories.manage'));

create policy territory_assignments_select on public.territory_assignments for select to authenticated
using (
  public.can_read_territory(territory_id)
  or (assignee_user_id = auth.uid() and public.has_congregation_permission(congregation_id, 'territories.read_own'))
);
create policy territory_assignments_insert on public.territory_assignments for insert to authenticated
with check (public.can_create_territory_assignment(congregation_id, territory_id, assignee_user_id));
create policy territory_assignments_update on public.territory_assignments for update to authenticated
using (public.can_write_territory_assignment(id)) with check (public.can_write_territory_assignment(id));
create policy territory_assignments_delete on public.territory_assignments for delete to authenticated
using (
  public.has_congregation_permission(congregation_id, 'territories.manage')
  or (
    public.has_congregation_permission(congregation_id, 'territories.write_group')
    and public.can_write_territory_assignment(id)
  )
);

create policy tasks_select on public.tasks for select to authenticated
using (public.can_read_task(id));
create policy tasks_insert on public.tasks for insert to authenticated
with check (public.can_create_task(congregation_id, assignee_user_id));
create policy tasks_update on public.tasks for update to authenticated
using (public.can_write_task(id)) with check (public.can_write_task(id));
create policy tasks_delete on public.tasks for delete to authenticated
using (public.can_write_task(id));

create policy notifications_select on public.notifications for select to authenticated
using (user_id = auth.uid() or public.has_congregation_permission(congregation_id, 'notifications.read_all'));
create policy notifications_insert on public.notifications for insert to authenticated
with check (public.is_congregation_member(congregation_id) and public.has_congregation_permission(congregation_id, 'notifications.manage'));
create policy notifications_update on public.notifications for update to authenticated
using (user_id = auth.uid() or public.has_congregation_permission(congregation_id, 'notifications.manage'))
with check (user_id = auth.uid() or public.has_congregation_permission(congregation_id, 'notifications.manage'));
create policy notifications_delete on public.notifications for delete to authenticated
using (user_id = auth.uid() or public.has_congregation_permission(congregation_id, 'notifications.manage'));

create policy documents_select on public.documents for select to authenticated
using (uploaded_by = auth.uid() or public.has_congregation_permission(congregation_id, 'documents.read_confidential'));
create policy documents_insert on public.documents for insert to authenticated
with check (public.is_congregation_member(congregation_id) and public.has_congregation_permission(congregation_id, 'documents.manage'));
create policy documents_update on public.documents for update to authenticated
using (public.has_congregation_permission(congregation_id, 'documents.manage'))
with check (public.has_congregation_permission(congregation_id, 'documents.manage'));
create policy documents_delete on public.documents for delete to authenticated
using (public.has_congregation_permission(congregation_id, 'documents.manage'));

create policy data_versions_select on public.data_versions for select to authenticated
using (public.is_congregation_member(congregation_id));

create policy sync_operations_select on public.sync_operations for select to authenticated
using (
  not public.is_platform_admin()
  and user_id = auth.uid()
  and (congregation_id is null or public.is_congregation_member(congregation_id))
);

create policy audit_logs_select on public.audit_logs for select to authenticated
using (public.can_read_audit(congregation_id, entity_type));

create policy device_sessions_select on public.device_sessions for select to authenticated
using (user_id = auth.uid() or public.is_platform_admin());
create policy device_sessions_update on public.device_sessions for update to authenticated
using (user_id = auth.uid() or public.is_platform_admin())
with check (user_id = auth.uid() or public.is_platform_admin());

create policy support_requests_select on public.support_requests for select to authenticated
using (public.is_platform_admin());
create policy support_requests_insert on public.support_requests for insert to authenticated
with check (
  auth.uid() is not null
  and exists (
    select 1 from public.congregations c
    where c.code = support_requests.congregation_code
      and public.is_congregation_member(c.id)
  )
);
create policy support_requests_update on public.support_requests for update to authenticated
using (public.is_platform_admin()) with check (public.is_platform_admin());

do $$
declare
  r record;
begin
  for r in select unnest(array[
    'meeting_agendas', 'meeting_decisions', 'weekly_programs', 'meeting_assignments',
    'service_groups', 'publishers', 'group_members', 'service_reports',
    'pioneer_records', 'group_visits', 'territories', 'territory_assignments',
    'calendar_events', 'tasks', 'notifications', 'documents', 'data_versions',
    'publisher_consents', 'audit_logs', 'sync_operations'
  ]) as table_name loop
    execute format(
      'create policy mfa_enforcement on public.%I as restrictive for all to authenticated using (public.mfa_satisfied()) with check (public.mfa_satisfied())',
      r.table_name
    );
  end loop;
end;
$$;

do $$
declare
  r record;
begin
  for r in select unnest(array[
    'profiles', 'congregation_memberships', 'user_roles', 'invitations',
    'roles', 'permissions', 'role_permissions', 'platform_admins', 'device_sessions'
  ]) as table_name loop
    execute format(
      'create policy mfa_insert_enforcement on public.%I as restrictive for insert to authenticated with check (public.mfa_satisfied())',
      r.table_name
    );
    execute format(
      'create policy mfa_update_enforcement on public.%I as restrictive for update to authenticated using (public.mfa_satisfied()) with check (public.mfa_satisfied())',
      r.table_name
    );
    execute format(
      'create policy mfa_delete_enforcement on public.%I as restrictive for delete to authenticated using (public.mfa_satisfied())',
      r.table_name
    );
  end loop;
end;
$$;
