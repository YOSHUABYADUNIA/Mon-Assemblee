insert into public.roles (id, label_fr, is_appointed) values
  ('COBE_COORDINATOR', 'Coordinateur du collège des anciens', true)
on conflict (id) do update set
  label_fr = excluded.label_fr,
  is_appointed = excluded.is_appointed;

alter table public.profiles add column if not exists phone text;

create table if not exists public.meeting_programs (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  week_start date,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.ministry_activities (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  member_id text not null references public.members(id) on delete cascade,
  year integer not null check (year between 2000 and 2100),
  month integer not null check (month between 1 and 12),
  hours numeric not null default 0,
  bible_studies integer not null default 0,
  notes text,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (member_id, year, month)
);

create index if not exists meeting_programs_congregation_idx on public.meeting_programs(congregation_id);
create index if not exists ministry_activities_congregation_idx on public.ministry_activities(congregation_id);
create index if not exists ministry_activities_member_idx on public.ministry_activities(member_id);

create or replace function public.is_platform_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.platform_admins pa
    where pa.user_id = auth.uid() and pa.is_active = true
  ) or exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role_id = 'TECHNICAL_ADMIN' and p.status = 'active'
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
          public.has_congregation_role(target.congregation_id, array['SECRETARY', 'COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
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
        and public.has_congregation_role(target.congregation_id, array['COBE_COORDINATOR', 'LOCAL_ADMIN'])
    );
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
    if new.email is distinct from old.email and not public.is_platform_admin() then
      raise exception 'Seul un administrateur technique peut modifier l’e-mail d’un profil';
    end if;
    if new.id = auth.uid() and new.role_id is distinct from old.role_id and not public.is_platform_admin() then
      raise exception 'Vous ne pouvez pas modifier votre propre rôle';
    end if;
    if old.role_id in ('COBE_COORDINATOR', 'LOCAL_ADMIN', 'TECHNICAL_ADMIN')
      and new.role_id is distinct from old.role_id
      and not public.is_platform_admin() then
      raise exception 'Seul un administrateur technique peut modifier un compte privilégié';
    end if;
    if new.role_id is distinct from old.role_id then
      if not public.is_platform_admin() then
        if not public.has_congregation_role(old.congregation_id, array['COBE_COORDINATOR']) then
          raise exception 'Seul le coordinateur COBE ou un administrateur technique peut attribuer un rôle';
        end if;
        if new.role_id in ('COBE_COORDINATOR', 'LOCAL_ADMIN', 'TECHNICAL_ADMIN') then
          raise exception 'Seul un administrateur technique peut attribuer ce rôle';
        end if;
      end if;
    end if;
    if (new.congregation_id is distinct from old.congregation_id
      or new.group_id is distinct from old.group_id
      or new.status is distinct from old.status)
      and not public.is_platform_admin()
      and not public.has_congregation_role(old.congregation_id, array['LOCAL_ADMIN']) then
      raise exception 'Seul un administrateur local ou technique peut modifier ces champs';
    end if;
  end if;
  if tg_op = 'UPDATE'
    and new.role_id is distinct from old.role_id
    and new.role_id in ('COBE_COORDINATOR', 'LOCAL_ADMIN', 'TECHNICAL_ADMIN')
    and not public.is_platform_admin() then
    raise exception 'Seul un administrateur technique peut attribuer ce rôle';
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
    jsonb_build_object('id', 'm_' || new.id, 'name', new.full_name, 'role', 'Proclamateur', 'group', v_group_name, 'user_id', new.id, 'phone', new.phone)
  )
  on conflict (id) do update set
    congregation_id = excluded.congregation_id,
    group_id = excluded.group_id,
    group_name = excluded.group_name,
    payload = public.members.payload || jsonb_build_object('name', new.full_name, 'user_id', new.id, 'group', v_group_name, 'phone', new.phone);
  return new;
end;
$$;

drop trigger if exists profiles_sync_member on public.profiles;
create trigger profiles_sync_member
after insert or update of congregation_id, group_id, full_name, phone on public.profiles
for each row execute function public.sync_profile_member();

create or replace function public.can_read_member(target_member_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.members m
    where m.id = target_member_id
      and public.is_congregation_member(m.congregation_id)
      and (
        m.user_id = auth.uid()
        or public.has_congregation_role(m.congregation_id, array['SECRETARY', 'COBE', 'COBE_COORDINATOR', 'VCM_COORDINATOR', 'LOCAL_ADMIN'])
        or (
          m.group_id is not null
          and public.has_congregation_role(m.congregation_id, array['GROUP_OVERSEER'])
          and public.is_group_overseer(m.group_id)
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
        or public.has_congregation_role(t.congregation_id, array['COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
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
        public.has_congregation_role(t.congregation_id, array['COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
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
    public.has_congregation_role(target_congregation_id, array['COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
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

create or replace function public.can_read_meeting_program(target_program_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.meeting_programs mp
    where mp.id = target_program_id
      and public.is_congregation_member(mp.congregation_id)
  );
$$;

create or replace function public.can_write_meeting_program(target_program_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.meeting_programs mp
    where mp.id = target_program_id
      and public.is_congregation_member(mp.congregation_id)
      and public.has_congregation_role(mp.congregation_id, array['VCM_COORDINATOR', 'COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
  );
$$;

create or replace function public.can_create_meeting_program(target_congregation_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id)
    and public.has_congregation_role(target_congregation_id, array['VCM_COORDINATOR', 'COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN']);
$$;

create or replace function public.can_read_ministry_activity(target_activity_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.ministry_activities ma
    join public.members m on m.id = ma.member_id
    where ma.id = target_activity_id
      and public.is_congregation_member(ma.congregation_id)
      and (
        m.user_id = auth.uid()
        or public.has_congregation_role(ma.congregation_id, array['SECRETARY', 'COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
        or (
          m.group_id is not null
          and public.has_congregation_role(ma.congregation_id, array['GROUP_OVERSEER'])
          and public.is_group_overseer(m.group_id)
        )
      )
  );
$$;

create or replace function public.can_write_ministry_activity(target_activity_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.ministry_activities ma
    join public.members m on m.id = ma.member_id
    where ma.id = target_activity_id
      and public.is_congregation_member(ma.congregation_id)
      and (
        public.has_congregation_role(ma.congregation_id, array['COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
        or m.user_id = auth.uid()
        or (
          m.group_id is not null
          and public.has_congregation_role(ma.congregation_id, array['GROUP_OVERSEER'])
          and public.is_group_overseer(m.group_id)
        )
      )
  );
$$;

create or replace function public.can_create_ministry_activity(target_congregation_id uuid, target_member_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id) and exists (
    select 1 from public.members m
    where m.id = target_member_id
      and m.congregation_id = target_congregation_id
      and (
        public.has_congregation_role(target_congregation_id, array['COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
        or m.user_id = auth.uid()
        or (
          m.group_id is not null
          and public.has_congregation_role(target_congregation_id, array['GROUP_OVERSEER'])
          and public.is_group_overseer(m.group_id)
        )
      )
  );
$$;

create or replace function public.enforce_coordinator_ministry_integrity()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if tg_op = 'UPDATE' and new.congregation_id is distinct from old.congregation_id then
    raise exception 'La congrégation d’une donnée ne peut pas être modifiée';
  end if;
  if tg_table_name = 'meeting_programs' then
    new.payload := new.payload || jsonb_build_object('id', new.id, 'date', new.week_start);
  end if;
  if tg_table_name = 'ministry_activities' then
    if not exists (
      select 1 from public.members m
      where m.id = new.member_id and m.congregation_id = new.congregation_id
    ) then
      raise exception 'Le membre appartient à une autre congrégation';
    end if;
    new.payload := new.payload || jsonb_build_object(
      'id', new.id,
      'memberId', new.member_id,
      'year', new.year,
      'month', new.month,
      'hours', new.hours,
      'bibleStudies', new.bible_studies,
      'notes', new.notes
    );
    if tg_op = 'UPDATE'
      and not public.has_congregation_role(new.congregation_id, array['COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
      and (new.member_id is distinct from old.member_id
        or new.year is distinct from old.year
        or new.month is distinct from old.month) then
      raise exception 'Seul un responsable autorisé peut modifier le membre, l’année ou le mois';
    end if;
  end if;
  return new;
end;
$$;

do $$
declare
  r record;
begin
  for r in select unnest(array['meeting_programs', 'ministry_activities']) as table_name loop
    execute format('drop trigger if exists coordinator_ministry_integrity on public.%I', r.table_name);
    execute format('create trigger coordinator_ministry_integrity before insert or update on public.%I for each row execute function public.enforce_coordinator_ministry_integrity()', r.table_name);
    execute format('drop trigger if exists coordinator_ministry_updated_at on public.%I', r.table_name);
    execute format('create trigger coordinator_ministry_updated_at before update on public.%I for each row execute function public.set_updated_at()', r.table_name);
    execute format('drop trigger if exists coordinator_ministry_audit on public.%I', r.table_name);
    execute format('create trigger coordinator_ministry_audit after insert or update or delete on public.%I for each row execute function public.audit_main_data()', r.table_name);
    execute format('alter table public.%I enable row level security', r.table_name);
    execute format('revoke all on public.%I from anon', r.table_name);
    execute format('grant select, insert, update, delete on public.%I to authenticated', r.table_name);
  end loop;
end;
$$;

create policy meeting_programs_select on public.meeting_programs for select to authenticated
using (public.can_read_meeting_program(id));
create policy meeting_programs_insert on public.meeting_programs for insert to authenticated
with check (public.can_create_meeting_program(congregation_id));
create policy meeting_programs_update on public.meeting_programs for update to authenticated
using (public.can_write_meeting_program(id)) with check (public.can_write_meeting_program(id));
create policy meeting_programs_delete on public.meeting_programs for delete to authenticated
using (public.has_congregation_role(congregation_id, array['VCM_COORDINATOR', 'COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN']));

create policy ministry_activities_select on public.ministry_activities for select to authenticated
using (public.can_read_ministry_activity(id));
create policy ministry_activities_insert on public.ministry_activities for insert to authenticated
with check (public.can_create_ministry_activity(congregation_id, member_id));
create policy ministry_activities_update on public.ministry_activities for update to authenticated
using (public.can_write_ministry_activity(id)) with check (public.can_write_ministry_activity(id));
create policy ministry_activities_delete on public.ministry_activities for delete to authenticated
using (public.can_write_ministry_activity(id));

do $$
declare
  r record;
begin
  for r in select unnest(array['meeting_programs', 'ministry_activities']) as table_name loop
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

do $$
declare
  r record;
begin
  for r in select p.oid::regprocedure as signature
from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public'
    and p.proname in (
      'can_read_meeting_program', 'can_write_meeting_program', 'can_create_meeting_program',
      'can_read_ministry_activity', 'can_write_ministry_activity', 'can_create_ministry_activity',
      'can_read_profile', 'can_manage_profile', 'sync_profile_member', 'enforce_profile_security',
      'enforce_coordinator_ministry_integrity', 'can_read_member', 'can_read_task',
      'can_write_task', 'can_create_task'
    ) loop
    execute format('revoke all on function %s from public', r.signature);
    execute format('grant execute on function %s to authenticated, service_role', r.signature);
  end loop;
end;
$$;
