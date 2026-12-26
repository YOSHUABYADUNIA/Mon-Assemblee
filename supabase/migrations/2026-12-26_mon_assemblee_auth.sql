create table public.roles (
  id text primary key,
  label_fr text not null,
  is_appointed boolean not null default false
);

create table public.congregations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  code text not null unique,
  status text not null default 'active' check (status in ('active', 'suspended')),
  created_at timestamptz not null default now()
);

create table public.service_groups (
  id uuid primary key default gen_random_uuid(),
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  name text not null,
  overseer_user_id uuid,
  unique (congregation_id, name)
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text not null default '',
  congregation_id uuid references public.congregations(id) on delete set null,
  role_id text references public.roles(id),
  group_id uuid references public.service_groups(id) on delete set null,
  status text not null default 'pending' check (status in ('pending', 'active', 'suspended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.platform_admins (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  is_active boolean not null default true
);

create table public.members (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete set null,
  group_id uuid references public.service_groups(id) on delete set null,
  group_name text,
  role text not null default 'Proclamateur',
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.service_reports (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  member_id text references public.members(id) on delete set null,
  owner_user_id uuid references public.profiles(id) on delete set null,
  group_id uuid references public.service_groups(id) on delete set null,
  payload jsonb not null default '{}'::jsonb,
  is_locked boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.tasks (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  assignee_user_id uuid references public.profiles(id) on delete set null,
  assignee_member_id text references public.members(id) on delete set null,
  group_id uuid references public.service_groups(id) on delete set null,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  congregation_id uuid references public.congregations(id) on delete set null,
  actor_user_id uuid,
  action text not null,
  entity_type text not null,
  entity_id text,
  old_values jsonb,
  new_values jsonb,
  created_at timestamptz not null default now()
);

create table public.setup_secrets (
  id boolean primary key default true check (id),
  code text not null
);

insert into public.setup_secrets (id, code) values (true, gen_random_uuid()::text);

insert into public.roles (id, label_fr, is_appointed) values
  ('PROCLAIMER', 'Proclamateur', false),
  ('GROUP_OVERSEER', 'Surveillant de groupe', true),
  ('SERVICE_OVERSEER', 'Surveillant du territoire', true),
  ('SECRETARY', 'Secrétaire', true),
  ('COBE', 'Anciens', true),
  ('LOCAL_ADMIN', 'Administrateur local', true),
  ('VCM_COORDINATOR', 'Coordinateur VCM', true),
  ('TECHNICAL_ADMIN', 'Administrateur technique', true);

create index members_congregation_idx on public.members(congregation_id);
create index members_user_idx on public.members(user_id);
create index service_reports_congregation_idx on public.service_reports(congregation_id);
create index service_reports_member_idx on public.service_reports(member_id);
create index tasks_congregation_idx on public.tasks(congregation_id);
create index tasks_assignee_idx on public.tasks(assignee_user_id);

create or replace function public.is_platform_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.platform_admins pa
    where pa.user_id = auth.uid() and pa.is_active = true
  );
$$;

create or replace function public.is_congregation_member(target_congregation_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select not public.is_platform_admin() and exists (
    select 1 from public.profiles p
    join public.congregations c on c.id = p.congregation_id
    where p.id = auth.uid()
      and p.congregation_id = target_congregation_id
      and p.status = 'active'
      and c.status = 'active'
  );
$$;

create or replace function public.has_congregation_role(target_congregation_id uuid, allowed_roles text[])
returns boolean language sql stable security definer set search_path = '' as $$
  select not public.is_platform_admin() and exists (
    select 1 from public.profiles p
    join public.congregations c on c.id = p.congregation_id
    where p.id = auth.uid()
      and p.congregation_id = target_congregation_id
      and p.status = 'active'
      and c.status = 'active'
      and p.role_id = any(allowed_roles)
  );
$$;

create or replace function public.is_group_overseer(target_group_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.service_groups sg
    where sg.id = target_group_id
      and public.is_congregation_member(sg.congregation_id)
      and (
        sg.overseer_user_id = auth.uid()
        or exists (
          select 1 from public.profiles p
          where p.id = auth.uid()
            and p.group_id = sg.id
            and p.role_id = 'GROUP_OVERSEER'
            and p.status = 'active'
        )
      )
  );
$$;

create or replace function public.can_read_member(target_member_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.members m
    where m.id = target_member_id
      and public.is_congregation_member(m.congregation_id)
      and (
        m.user_id = auth.uid()
        or public.has_congregation_role(m.congregation_id, array['SECRETARY', 'COBE', 'LOCAL_ADMIN'])
        or (
          m.group_id is not null
          and public.has_congregation_role(m.congregation_id, array['GROUP_OVERSEER'])
          and public.is_group_overseer(m.group_id)
        )
      )
  );
$$;

create or replace function public.can_write_member(target_member_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.members m
    where m.id = target_member_id
      and public.is_congregation_member(m.congregation_id)
      and (
        m.user_id = auth.uid()
        or public.has_congregation_role(m.congregation_id, array['LOCAL_ADMIN'])
        or (
          m.group_id is not null
          and public.has_congregation_role(m.congregation_id, array['GROUP_OVERSEER'])
          and public.is_group_overseer(m.group_id)
        )
      )
  );
$$;

create or replace function public.can_create_member(target_congregation_id uuid, target_user_id uuid, target_group_id uuid, target_role text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id) and (
    public.has_congregation_role(target_congregation_id, array['LOCAL_ADMIN'])
    or (
      target_user_id = auth.uid()
      and target_group_id is null
      and target_role = 'Proclamateur'
    )
    or (
      target_group_id is not null
      and public.has_congregation_role(target_congregation_id, array['GROUP_OVERSEER'])
      and public.is_group_overseer(target_group_id)
      and (target_user_id is null or target_user_id = auth.uid())
      and target_role = 'Proclamateur'
    )
  );
$$;

create or replace function public.can_read_report(target_report_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.service_reports sr
    left join public.members m on m.id = sr.member_id
    where sr.id = target_report_id
      and public.is_congregation_member(sr.congregation_id)
      and (
        sr.owner_user_id = auth.uid()
        or m.user_id = auth.uid()
        or public.has_congregation_role(sr.congregation_id, array['SECRETARY', 'COBE', 'LOCAL_ADMIN'])
        or (
          sr.group_id is not null
          and public.has_congregation_role(sr.congregation_id, array['GROUP_OVERSEER'])
          and public.is_group_overseer(sr.group_id)
        )
      )
  );
$$;

create or replace function public.can_write_report(target_report_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.service_reports sr
    left join public.members m on m.id = sr.member_id
    where sr.id = target_report_id
      and public.is_congregation_member(sr.congregation_id)
      and (
        public.has_congregation_role(sr.congregation_id, array['SECRETARY', 'LOCAL_ADMIN'])
        or (
          not sr.is_locked
          and (
            sr.owner_user_id = auth.uid()
            or m.user_id = auth.uid()
            or (
              sr.group_id is not null
              and public.has_congregation_role(sr.congregation_id, array['GROUP_OVERSEER'])
              and public.is_group_overseer(sr.group_id)
            )
          )
        )
      )
  );
$$;

create or replace function public.can_create_report(target_congregation_id uuid, target_member_id text, target_owner_user_id uuid, target_group_id uuid, target_locked boolean)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id) and (
    public.has_congregation_role(target_congregation_id, array['SECRETARY', 'LOCAL_ADMIN'])
    or (
      not coalesce(target_locked, false)
      and exists (
        select 1 from public.members m
        where m.id = target_member_id
          and m.congregation_id = target_congregation_id
          and (
            (m.user_id = auth.uid() and target_owner_user_id is null or m.user_id = auth.uid() and target_owner_user_id = auth.uid())
            or (
              target_group_id is not null
              and m.group_id = target_group_id
              and public.has_congregation_role(target_congregation_id, array['GROUP_OVERSEER'])
              and public.is_group_overseer(target_group_id)
            )
          )
      )
    )
  );
$$;

create or replace function public.can_read_task(target_task_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.tasks t
    left join public.members m on m.id = t.assignee_member_id
    where t.id = target_task_id
      and public.is_congregation_member(t.congregation_id)
      and (
        t.assignee_user_id = auth.uid()
        or m.user_id = auth.uid()
        or public.has_congregation_role(t.congregation_id, array['COBE', 'LOCAL_ADMIN'])
        or (
          t.group_id is not null
          and public.has_congregation_role(t.congregation_id, array['GROUP_OVERSEER'])
          and public.is_group_overseer(t.group_id)
        )
      )
  );
$$;

create or replace function public.can_write_task(target_task_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.tasks t
    left join public.members m on m.id = t.assignee_member_id
    where t.id = target_task_id
      and public.is_congregation_member(t.congregation_id)
      and (
        public.has_congregation_role(t.congregation_id, array['COBE', 'LOCAL_ADMIN'])
        or t.assignee_user_id = auth.uid()
        or m.user_id = auth.uid()
        or (
          t.group_id is not null
          and public.has_congregation_role(t.congregation_id, array['GROUP_OVERSEER'])
          and public.is_group_overseer(t.group_id)
        )
      )
  );
$$;

create or replace function public.can_create_task(target_congregation_id uuid, target_assignee_user_id uuid, target_assignee_member_id text, target_group_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id) and (
    public.has_congregation_role(target_congregation_id, array['COBE', 'LOCAL_ADMIN'])
    or (
      target_assignee_user_id = auth.uid()
      or exists (
        select 1 from public.members m
        where m.id = target_assignee_member_id
          and m.congregation_id = target_congregation_id
          and m.user_id = auth.uid()
      )
    )
    or (
      target_group_id is not null
      and public.has_congregation_role(target_congregation_id, array['GROUP_OVERSEER'])
      and public.is_group_overseer(target_group_id)
      and exists (
        select 1 from public.members m
        where m.id = target_assignee_member_id
          and m.congregation_id = target_congregation_id
          and m.group_id = target_group_id
      )
    )
  );
$$;

create or replace function public.can_read_profile(target_profile_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select target_profile_id = auth.uid()
    or public.is_platform_admin()
    or exists (
      select 1 from public.profiles target
      where target.id = target_profile_id
        and target.congregation_id is not null
        and (
          public.has_congregation_role(target.congregation_id, array['SECRETARY', 'COBE', 'LOCAL_ADMIN'])
          or (
            target.group_id is not null
            and public.has_congregation_role(target.congregation_id, array['GROUP_OVERSEER'])
            and public.is_group_overseer(target.group_id)
          )
        )
    );
$$;

create or replace function public.can_manage_profile(target_profile_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select target_profile_id = auth.uid()
    or public.is_platform_admin()
    or exists (
      select 1 from public.profiles target
      where target.id = target_profile_id
        and target.congregation_id is not null
        and public.has_congregation_role(target.congregation_id, array['LOCAL_ADMIN'])
    );
$$;

create or replace function public.requires_mfa()
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin() or exists (
    select 1 from public.profiles p
    where p.id = auth.uid()
      and p.status = 'active'
      and p.role_id in ('GROUP_OVERSEER', 'SERVICE_OVERSEER', 'SECRETARY', 'COBE', 'LOCAL_ADMIN', 'VCM_COORDINATOR', 'TECHNICAL_ADMIN')
  ) or exists (
    select 1 from public.members m
    where m.user_id = auth.uid()
      and m.role in ('Ancien', 'Assistant ministériel', 'Surveillant de groupe', 'Surveillant du territoire', 'Secrétaire')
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

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_congregation_id uuid;
  v_congregation_code text;
  v_congregation_name text;
  v_setup_code text;
  v_role_id text;
  v_status text;
begin
  v_congregation_code := nullif(new.raw_user_meta_data ->> 'congregation_code', '');
  v_congregation_name := nullif(new.raw_user_meta_data ->> 'congregation_name', '');
  v_setup_code := nullif(new.raw_user_meta_data ->> 'setup_code', '');
  v_congregation_id := null;
  v_role_id := null;
  v_status := 'pending';
  if not exists (select 1 from public.congregations) then
    if v_setup_code is not null and exists (select 1 from public.setup_secrets where code = v_setup_code) then
      insert into public.congregations (name, code)
      values (coalesce(v_congregation_name, 'Mon Assemblée'), coalesce(v_congregation_code, 'MON-ASSEMBLEE'))
      returning id into v_congregation_id;
      delete from public.setup_secrets;
      v_role_id := 'LOCAL_ADMIN';
      v_status := 'active';
    end if;
  else
    select c.id into v_congregation_id
    from public.congregations c
    where c.code = v_congregation_code and c.status = 'active';
    if v_congregation_id is not null then
      v_role_id := 'PROCLAIMER';
      v_status := 'active';
    end if;
  end if;
  insert into public.profiles (id, email, full_name, congregation_id, role_id, status)
  values (new.id, new.email, coalesce(new.raw_user_meta_data ->> 'full_name', ''), v_congregation_id, v_role_id, v_status)
  on conflict (id) do nothing;
  return new;
end;
$$;

create or replace function public.sync_profile_member()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_group_name text;
begin
  if new.congregation_id is null then
    return new;
  end if;
  select name into v_group_name from public.service_groups where id = new.group_id and congregation_id = new.congregation_id;
  insert into public.members (id, congregation_id, user_id, group_id, group_name, role, payload)
  values (
    'm_' || new.id,
    new.congregation_id,
    new.id,
    new.group_id,
    v_group_name,
    'Proclamateur',
    jsonb_build_object('id', 'm_' || new.id, 'name', new.full_name, 'role', 'Proclamateur', 'group', v_group_name, 'user_id', new.id)
  )
  on conflict (id) do update set
    congregation_id = excluded.congregation_id,
    group_id = excluded.group_id,
    group_name = excluded.group_name,
    payload = public.members.payload || jsonb_build_object('name', new.full_name, 'user_id', new.id, 'group', v_group_name);
  return new;
end;
$$;

create or replace function public.enforce_profile_security()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if tg_op = 'INSERT' and not public.is_platform_admin() then
    if new.role_id is not null and new.role_id <> 'PROCLAIMER' then
      raise exception 'Un compte ne peut pas s’attribuer un rôle élevé à sa création';
    end if;
  end if;
  if tg_op = 'UPDATE' then
    if new.congregation_id is distinct from old.congregation_id
      or new.role_id is distinct from old.role_id
      or new.group_id is distinct from old.group_id
      or new.status is distinct from old.status then
      if not public.is_platform_admin()
        and not public.has_congregation_role(old.congregation_id, array['LOCAL_ADMIN']) then
        raise exception 'Seul un administrateur local peut modifier le rôle ou la congrégation';
      end if;
    end if;
    if new.role_id = 'LOCAL_ADMIN' and not public.is_platform_admin() then
      raise exception 'Seul un administrateur technique peut attribuer le rôle LOCAL_ADMIN';
    end if;
  end if;
  if new.congregation_id is not null and new.group_id is not null and not exists (
    select 1 from public.service_groups sg
    where sg.id = new.group_id and sg.congregation_id = new.congregation_id
  ) then
    raise exception 'Le groupe appartient à une autre congrégation';
  end if;
  return new;
end;
$$;

create or replace function public.enforce_group_integrity()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if tg_op = 'UPDATE' and new.congregation_id is distinct from old.congregation_id then
    raise exception 'La congrégation d’un groupe ne peut pas être modifiée';
  end if;
  if new.overseer_user_id is not null and not exists (
    select 1 from public.profiles p
    where p.id = new.overseer_user_id
      and p.congregation_id = new.congregation_id
      and p.status = 'active'
  ) then
    raise exception 'Le surveillant du groupe appartient à une autre congrégation';
  end if;
  if tg_op = 'UPDATE'
    and not public.has_congregation_role(new.congregation_id, array['SERVICE_OVERSEER', 'LOCAL_ADMIN'])
    and (new.overseer_user_id is distinct from old.overseer_user_id) then
    raise exception 'Seul le surveillant du territoire ou un administrateur local peut modifier l’encadrement';
  end if;
  return new;
end;
$$;

create or replace function public.enforce_main_data_integrity()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_congregation_id uuid;
begin
  if auth.uid() is null then
    return new;
  end if;
  v_congregation_id := new.congregation_id;
  if tg_op = 'UPDATE' and new.congregation_id is distinct from old.congregation_id then
    raise exception 'La congrégation d’une donnée ne peut pas être modifiée';
  end if;
  if tg_table_name = 'members' then
    if tg_op = 'INSERT' and new.user_id = auth.uid()
      and new.id <> 'm_' || auth.uid()::text
      and not public.has_congregation_role(v_congregation_id, array['LOCAL_ADMIN']) then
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
    if tg_op = 'UPDATE' and not public.has_congregation_role(v_congregation_id, array['LOCAL_ADMIN']) then
      if new.user_id is distinct from old.user_id
        or new.group_id is distinct from old.group_id
        or new.role is distinct from old.role then
        raise exception 'Seul un administrateur local peut modifier ces champs de membre';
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
    if tg_op = 'UPDATE' and not public.has_congregation_role(v_congregation_id, array['COBE', 'LOCAL_ADMIN']) then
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

create or replace function public.audit_main_data()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_congregation_id uuid;
  v_entity_id text;
  v_old jsonb;
  v_new jsonb;
begin
  if tg_op = 'DELETE' then
    v_congregation_id := old.congregation_id;
    v_entity_id := old.id::text;
    v_old := to_jsonb(old);
  elsif tg_op = 'UPDATE' then
    v_congregation_id := new.congregation_id;
    v_entity_id := new.id::text;
    v_old := to_jsonb(old);
    v_new := to_jsonb(new);
  else
    v_congregation_id := new.congregation_id;
    v_entity_id := new.id::text;
    v_new := to_jsonb(new);
  end if;
  insert into public.audit_logs (congregation_id, actor_user_id, action, entity_type, entity_id, old_values, new_values)
  values (
    v_congregation_id,
    auth.uid(),
    lower(tg_op),
    tg_table_name,
    v_entity_id,
    v_old,
    v_new
  );
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

create or replace function public.prevent_audit_mutation()
returns trigger language plpgsql as $$
begin
  raise exception 'Les journaux d’audit sont en ajout seul';
end;
$$;

create or replace function public.set_updated_at()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

drop trigger if exists profiles_sync_member on public.profiles;
create trigger profiles_sync_member
after insert or update of congregation_id, group_id, full_name on public.profiles
for each row execute function public.sync_profile_member();

drop trigger if exists profiles_protect on public.profiles;
create trigger profiles_protect
before insert or update on public.profiles
for each row execute function public.enforce_profile_security();

drop trigger if exists service_groups_integrity on public.service_groups;
create trigger service_groups_integrity
before insert or update on public.service_groups
for each row execute function public.enforce_group_integrity();

do $$
declare
  r record;
begin
  for r in select unnest(array['members', 'service_reports', 'tasks']) as table_name loop
    execute format('drop trigger if exists main_data_integrity on public.%I', r.table_name);
    execute format('create trigger main_data_integrity before insert or update on public.%I for each row execute function public.enforce_main_data_integrity()', r.table_name);
    execute format('drop trigger if exists main_data_updated_at on public.%I', r.table_name);
    execute format('create trigger main_data_updated_at before update on public.%I for each row execute function public.set_updated_at()', r.table_name);
    execute format('drop trigger if exists main_data_audit on public.%I', r.table_name);
    execute format('create trigger main_data_audit after insert or update or delete on public.%I for each row execute function public.audit_main_data()', r.table_name);
  end loop;
end;
$$;

drop trigger if exists profiles_updated_at on public.profiles;
create trigger profiles_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

drop trigger if exists profiles_audit on public.profiles;
create trigger profiles_audit
after insert or update or delete on public.profiles
for each row execute function public.audit_main_data();

drop trigger if exists prevent_audit_mutation on public.audit_logs;
create trigger prevent_audit_mutation
before update or delete on public.audit_logs
for each row execute function public.prevent_audit_mutation();

alter table public.roles enable row level security;
alter table public.congregations enable row level security;
alter table public.service_groups enable row level security;
alter table public.profiles enable row level security;
alter table public.platform_admins enable row level security;
alter table public.members enable row level security;
alter table public.service_reports enable row level security;
alter table public.tasks enable row level security;
alter table public.audit_logs enable row level security;
alter table public.setup_secrets enable row level security;

revoke all on public.setup_secrets from anon, authenticated, service_role;
revoke all on public.audit_logs from authenticated, service_role;
grant select on public.audit_logs to authenticated, service_role;
revoke insert, update, delete on public.congregations, public.platform_admins from authenticated;
grant select on public.congregations, public.platform_admins to authenticated;

do $$
declare
  r record;
begin
  for r in select unnest(array['roles', 'congregations', 'service_groups', 'profiles', 'platform_admins', 'members', 'service_reports', 'tasks', 'audit_logs', 'setup_secrets']) as table_name loop
    execute format('revoke all on public.%I from anon', r.table_name);
  end loop;
  for r in select unnest(array['service_groups', 'profiles', 'members', 'service_reports', 'tasks']) as table_name loop
    execute format('grant select, insert, update, delete on public.%I to authenticated', r.table_name);
  end loop;
  execute 'grant select, insert, update, delete on public.roles to authenticated';
end;
$$;

create policy roles_select on public.roles for select to authenticated using (true);
create policy roles_insert on public.roles for insert to authenticated with check (public.is_platform_admin());
create policy roles_update on public.roles for update to authenticated using (public.is_platform_admin()) with check (public.is_platform_admin());
create policy roles_delete on public.roles for delete to authenticated using (public.is_platform_admin());

create policy congregations_select on public.congregations for select to authenticated
using (public.is_platform_admin() or public.is_congregation_member(id));

create policy platform_admins_select on public.platform_admins for select to authenticated
using (user_id = auth.uid() or public.is_platform_admin());

create policy profiles_select on public.profiles for select to authenticated
using (public.can_read_profile(id));
create policy profiles_insert on public.profiles for insert to authenticated
with check (public.is_platform_admin());
create policy profiles_update on public.profiles for update to authenticated
using (public.can_manage_profile(id)) with check (public.can_manage_profile(id));
create policy profiles_delete on public.profiles for delete to authenticated
using (public.is_platform_admin());

create policy service_groups_select on public.service_groups for select to authenticated
using (
  public.is_congregation_member(congregation_id)
  and (
    public.has_congregation_role(congregation_id, array['SERVICE_OVERSEER', 'LOCAL_ADMIN'])
    or public.is_group_overseer(id)
  )
);
create policy service_groups_insert on public.service_groups for insert to authenticated
with check (public.has_congregation_role(congregation_id, array['SERVICE_OVERSEER', 'LOCAL_ADMIN']));
create policy service_groups_update on public.service_groups for update to authenticated
using (
  public.has_congregation_role(congregation_id, array['SERVICE_OVERSEER', 'LOCAL_ADMIN'])
  or public.is_group_overseer(id)
) with check (
  public.has_congregation_role(congregation_id, array['SERVICE_OVERSEER', 'LOCAL_ADMIN'])
  or public.is_group_overseer(id)
);
create policy service_groups_delete on public.service_groups for delete to authenticated
using (public.has_congregation_role(congregation_id, array['SERVICE_OVERSEER', 'LOCAL_ADMIN']));

create policy members_select on public.members for select to authenticated
using (public.can_read_member(id));
create policy members_insert on public.members for insert to authenticated
with check (public.can_create_member(congregation_id, user_id, group_id, role));
create policy members_update on public.members for update to authenticated
using (public.can_write_member(id)) with check (public.can_write_member(id));
create policy members_delete on public.members for delete to authenticated
using (public.has_congregation_role(congregation_id, array['LOCAL_ADMIN']));

create policy service_reports_select on public.service_reports for select to authenticated
using (public.can_read_report(id));
create policy service_reports_insert on public.service_reports for insert to authenticated
with check (public.can_create_report(congregation_id, member_id, owner_user_id, group_id, is_locked));
create policy service_reports_update on public.service_reports for update to authenticated
using (public.can_write_report(id)) with check (public.can_write_report(id));
create policy service_reports_delete on public.service_reports for delete to authenticated
using (public.has_congregation_role(congregation_id, array['SECRETARY', 'LOCAL_ADMIN']));

create policy tasks_select on public.tasks for select to authenticated
using (public.can_read_task(id));
create policy tasks_insert on public.tasks for insert to authenticated
with check (public.can_create_task(congregation_id, assignee_user_id, assignee_member_id, group_id));
create policy tasks_update on public.tasks for update to authenticated
using (public.can_write_task(id)) with check (public.can_write_task(id));
create policy tasks_delete on public.tasks for delete to authenticated
using (public.can_write_task(id));

create policy audit_logs_select on public.audit_logs for select to authenticated
using (
  (public.is_platform_admin() and entity_type = 'profiles')
  or (
    congregation_id is not null
    and public.is_congregation_member(congregation_id)
    and public.has_congregation_role(congregation_id, array['SECRETARY', 'COBE', 'LOCAL_ADMIN'])
  )
);

do $$
declare
  r record;
begin
  for r in select unnest(array['service_groups', 'members', 'service_reports', 'tasks']) as table_name loop
    execute format(
      'create policy congregation_isolation on public.%I as restrictive for all to authenticated using (public.is_congregation_member(congregation_id)) with check (public.is_congregation_member(congregation_id))',
      r.table_name
    );
    execute format(
      'create policy mfa_enforcement on public.%I as restrictive for all to authenticated using (public.mfa_satisfied()) with check (public.mfa_satisfied())',
      r.table_name
    );
  end loop;
end;
$$;

create policy mfa_enforcement on public.audit_logs as restrictive for all to authenticated
using (public.mfa_satisfied()) with check (public.mfa_satisfied());

do $$
declare
  r record;
begin
  for r in select unnest(array['profiles', 'roles', 'platform_admins']) as table_name loop
    execute format('create policy mfa_insert_enforcement on public.%I as restrictive for insert to authenticated with check (public.mfa_satisfied())', r.table_name);
    execute format('create policy mfa_update_enforcement on public.%I as restrictive for update to authenticated using (public.mfa_satisfied()) with check (public.mfa_satisfied())', r.table_name);
    execute format('create policy mfa_delete_enforcement on public.%I as restrictive for delete to authenticated using (public.mfa_satisfied())', r.table_name);
  end loop;
end;
$$;

do $$
declare
  r record;
begin
  for r in select p.oid::regprocedure as signature
from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public'
    and p.proname in (
      'is_platform_admin', 'is_congregation_member', 'has_congregation_role', 'is_group_overseer',
      'can_read_member', 'can_write_member', 'can_create_member',
      'can_read_report', 'can_write_report', 'can_create_report',
      'can_read_task', 'can_write_task', 'can_create_task',
      'can_read_profile', 'can_manage_profile', 'requires_mfa', 'has_aal2', 'mfa_satisfied'
    ) loop
    execute format('revoke all on function %s from public', r.signature);
    execute format('grant execute on function %s to authenticated, service_role', r.signature);
  end loop;
end;
$$;
