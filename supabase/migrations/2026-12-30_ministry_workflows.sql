create table if not exists public.preaching_reports (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  member_id text references public.members(id) on delete set null,
  owner_user_id uuid not null references public.profiles(id) on delete cascade,
  report_date date not null,
  pioneer_role text check (pioneer_role in ('PIONNIER_AUXILIAIRE', 'PIONNIER_PERMANENT', 'PIONNIER_SPECIAL', 'MISSIONNAIRE')),
  hours numeric not null default 0 check (hours >= 0),
  content text not null default '',
  status text not null default 'Envoyé' check (status in ('Brouillon', 'Envoyé', 'Lu')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint preaching_reports_pioneer_hours check (
    pioneer_role is null
    or (pioneer_role = 'PIONNIER_AUXILIAIRE' and hours = 30)
    or (pioneer_role = 'PIONNIER_PERMANENT' and hours = 50)
    or (pioneer_role = 'PIONNIER_SPECIAL' and hours = 100)
    or (pioneer_role = 'MISSIONNAIRE' and hours = 100)
  )
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  congregation_id uuid references public.congregations(id) on delete cascade,
  recipient_user_id uuid not null references public.profiles(id) on delete cascade,
  actor_user_id uuid references public.profiles(id) on delete set null,
  type text not null,
  title text not null,
  body text not null default '',
  entity_id text,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.meeting_program_assignments (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  meeting_program_id text references public.meeting_programs(id) on delete cascade,
  member_id text not null references public.members(id) on delete cascade,
  assignee_user_id uuid not null references public.profiles(id) on delete cascade,
  week_start date not null,
  session text not null check (session in ('semaine', 'week-end')),
  title text not null,
  notes text,
  assigned_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.preaching_reports enable row level security;
alter table public.notifications enable row level security;
alter table public.meeting_program_assignments enable row level security;

create index if not exists preaching_reports_congregation_idx on public.preaching_reports(congregation_id);
create index if not exists preaching_reports_owner_idx on public.preaching_reports(owner_user_id);
create index if not exists notifications_recipient_idx on public.notifications(recipient_user_id, is_read);
create index if not exists meeting_program_assignments_congregation_idx on public.meeting_program_assignments(congregation_id);
create index if not exists meeting_program_assignments_assignee_idx on public.meeting_program_assignments(assignee_user_id);

create or replace function public.can_read_preaching_report(target_report_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin()
    or private.is_technical_admin()
    or exists (
      select 1 from public.preaching_reports pr
      where pr.id = target_report_id
        and (
          pr.owner_user_id = auth.uid()
          or (
            public.is_congregation_member(pr.congregation_id)
            and public.has_congregation_role(pr.congregation_id, array['SECRETARY', 'COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
          )
        )
    );
$$;

create or replace function public.can_create_preaching_report(target_congregation_id uuid, target_owner_user_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin()
    or private.is_technical_admin()
    or (
      target_owner_user_id = auth.uid()
      and public.is_congregation_member(target_congregation_id)
    );
$$;

create or replace function public.can_write_preaching_report(target_report_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin()
    or private.is_technical_admin()
    or exists (
      select 1 from public.preaching_reports pr
      where pr.id = target_report_id
        and (
          pr.owner_user_id = auth.uid()
          or (
            public.is_congregation_member(pr.congregation_id)
            and public.has_congregation_role(pr.congregation_id, array['SECRETARY', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
          )
        )
    );
$$;

create or replace function public.can_read_meeting_assignment(target_assignment_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin()
    or private.is_technical_admin()
    or exists (
      select 1 from public.meeting_program_assignments a
      where a.id = target_assignment_id
        and (
          a.assignee_user_id = auth.uid()
          or (
            public.is_congregation_member(a.congregation_id)
            and public.has_congregation_role(a.congregation_id, array['COBE_COORDINATOR', 'VCM_COORDINATOR', 'SECRETARY', 'COBE', 'LOCAL_ADMIN'])
          )
        )
    );
$$;

create or replace function public.can_create_meeting_assignment(target_congregation_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select (
    (public.is_platform_admin() or private.is_technical_admin())
    and exists (select 1 from public.congregations c where c.id = target_congregation_id and c.status = 'active')
  ) or (
    public.is_congregation_member(target_congregation_id)
    and public.has_congregation_role(target_congregation_id, array['COBE_COORDINATOR', 'VCM_COORDINATOR', 'LOCAL_ADMIN'])
  );
$$;

create or replace function public.can_write_meeting_assignment(target_assignment_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin()
    or private.is_technical_admin()
    or exists (
      select 1 from public.meeting_program_assignments a
      where a.id = target_assignment_id
        and public.is_congregation_member(a.congregation_id)
        and public.has_congregation_role(a.congregation_id, array['COBE_COORDINATOR', 'VCM_COORDINATOR', 'LOCAL_ADMIN'])
    );
$$;

create or replace function public.enforce_preaching_report_integrity()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if tg_op = 'UPDATE' and (
    new.congregation_id is distinct from old.congregation_id
    or new.owner_user_id is distinct from old.owner_user_id
  ) then
    raise exception 'Le propriétaire ou l’assemblée d’un rapport ne peut pas être modifié';
  end if;
  if not exists (
    select 1 from public.profiles p
    where p.id = new.owner_user_id
      and p.congregation_id = new.congregation_id
      and p.status = 'active'
  ) then
    raise exception 'Le propriétaire du rapport doit appartenir à l’assemblée';
  end if;
  if new.member_id is not null and not exists (
    select 1 from public.members m
    where m.id = new.member_id and m.congregation_id = new.congregation_id
  ) then
    raise exception 'Le membre du rapport appartient à une autre assemblée';
  end if;
  return new;
end;
$$;

create or replace function public.enforce_meeting_assignment_integrity()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if tg_op = 'UPDATE' and new.congregation_id is distinct from old.congregation_id then
    raise exception 'L’assemblée d’une attribution ne peut pas être modifiée';
  end if;
  if not exists (
    select 1 from public.members m
    where m.id = new.member_id
      and m.congregation_id = new.congregation_id
      and m.user_id = new.assignee_user_id
  ) then
    raise exception 'Le membre doit être lié au compte destinataire dans la même assemblée';
  end if;
  if new.meeting_program_id is not null and not exists (
    select 1 from public.meeting_programs mp
    where mp.id = new.meeting_program_id and mp.congregation_id = new.congregation_id
  ) then
    raise exception 'Le programme appartient à une autre assemblée';
  end if;
  return new;
end;
$$;

create or replace function public.notify_preaching_report()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.status = 'Envoyé' and (tg_op = 'INSERT' or old.status is distinct from new.status) then
    insert into public.notifications (congregation_id, recipient_user_id, actor_user_id, type, title, body, entity_id)
    select
      new.congregation_id,
      p.id,
      auth.uid(),
      'preaching_report',
      'Rapport de prédication reçu',
      coalesce(p.full_name, '') || ' a envoyé un rapport du ' || new.report_date::text,
      new.id
    from public.profiles p
    where p.congregation_id = new.congregation_id
      and p.role_id = 'SECRETARY'
      and p.status = 'active';
  end if;
  return new;
end;
$$;

create or replace function public.notify_meeting_assignment()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT'
    or new.assignee_user_id is distinct from old.assignee_user_id
    or new.week_start is distinct from old.week_start
    or new.session is distinct from old.session
    or new.title is distinct from old.title
    or new.notes is distinct from old.notes then
    insert into public.notifications (congregation_id, recipient_user_id, actor_user_id, type, title, body, entity_id)
    values (
      new.congregation_id,
      new.assignee_user_id,
      auth.uid(),
      'meeting_assignment',
      'Nouvelle attribution de programme',
      new.title || ' • ' || new.week_start::text || ' • ' || new.session,
      new.id
    );
  end if;
  return new;
end;
$$;

revoke all on function public.can_read_preaching_report(text) from public, anon;
revoke all on function public.can_create_preaching_report(uuid, uuid) from public, anon;
revoke all on function public.can_write_preaching_report(text) from public, anon;
revoke all on function public.can_read_meeting_assignment(text) from public, anon;
revoke all on function public.can_create_meeting_assignment(uuid) from public, anon;
revoke all on function public.can_write_meeting_assignment(text) from public, anon;
grant execute on function public.can_read_preaching_report(text) to authenticated, service_role;
grant execute on function public.can_create_preaching_report(uuid, uuid) to authenticated, service_role;
grant execute on function public.can_write_preaching_report(text) to authenticated, service_role;
grant execute on function public.can_read_meeting_assignment(text) to authenticated, service_role;
grant execute on function public.can_create_meeting_assignment(uuid) to authenticated, service_role;
grant execute on function public.can_write_meeting_assignment(text) to authenticated, service_role;

revoke all on public.preaching_reports from anon;
revoke all on public.meeting_program_assignments from anon;
revoke all on public.notifications from anon;
grant select, insert, update, delete on public.preaching_reports to authenticated, service_role;
grant select, insert, update, delete on public.meeting_program_assignments to authenticated, service_role;
grant select, update on public.notifications to authenticated;
grant all on public.notifications to service_role;

create policy preaching_reports_select on public.preaching_reports for select to authenticated
using (public.can_read_preaching_report(id));
create policy preaching_reports_insert on public.preaching_reports for insert to authenticated
with check (public.can_create_preaching_report(congregation_id, owner_user_id));
create policy preaching_reports_update on public.preaching_reports for update to authenticated
using (public.can_write_preaching_report(id)) with check (public.can_write_preaching_report(id));
create policy preaching_reports_delete on public.preaching_reports for delete to authenticated
using (public.can_write_preaching_report(id));

create policy notifications_select on public.notifications for select to authenticated
using (recipient_user_id = auth.uid() or public.is_platform_admin() or private.is_technical_admin());
create policy notifications_update on public.notifications for update to authenticated
using (recipient_user_id = auth.uid()) with check (recipient_user_id = auth.uid());

create policy meeting_assignments_select on public.meeting_program_assignments for select to authenticated
using (public.can_read_meeting_assignment(id));
create policy meeting_assignments_insert on public.meeting_program_assignments for insert to authenticated
with check (public.can_create_meeting_assignment(congregation_id));
create policy meeting_assignments_update on public.meeting_program_assignments for update to authenticated
using (public.can_write_meeting_assignment(id)) with check (public.can_write_meeting_assignment(id));
create policy meeting_assignments_delete on public.meeting_program_assignments for delete to authenticated
using (public.can_write_meeting_assignment(id));

do $$
declare
  r record;
begin
  for r in select unnest(array['preaching_reports', 'meeting_program_assignments', 'notifications']) as table_name loop
    execute format(
      'create policy congregation_isolation on public.%I as restrictive for all to authenticated using (public.is_platform_admin() or private.is_technical_admin() or public.is_congregation_member(congregation_id)) with check (public.is_platform_admin() or private.is_technical_admin() or public.is_congregation_member(congregation_id))',
      r.table_name
    );
    execute format(
      'create policy mfa_enforcement on public.%I as restrictive for all to authenticated using (public.mfa_satisfied()) with check (public.mfa_satisfied())',
      r.table_name
    );
  end loop;
end;
$$;

drop trigger if exists preaching_reports_integrity on public.preaching_reports;
create trigger preaching_reports_integrity before insert or update on public.preaching_reports
for each row execute function public.enforce_preaching_report_integrity();
drop trigger if exists preaching_reports_updated_at on public.preaching_reports;
create trigger preaching_reports_updated_at before update on public.preaching_reports
for each row execute function public.set_updated_at();
drop trigger if exists preaching_reports_notify on public.preaching_reports;
create trigger preaching_reports_notify after insert or update of status on public.preaching_reports
for each row execute function public.notify_preaching_report();

drop trigger if exists meeting_assignments_integrity on public.meeting_program_assignments;
create trigger meeting_assignments_integrity before insert or update on public.meeting_program_assignments
for each row execute function public.enforce_meeting_assignment_integrity();
drop trigger if exists meeting_assignments_updated_at on public.meeting_program_assignments;
create trigger meeting_assignments_updated_at before update on public.meeting_program_assignments
for each row execute function public.set_updated_at();
drop trigger if exists meeting_assignments_notify on public.meeting_program_assignments;
create trigger meeting_assignments_notify after insert or update on public.meeting_program_assignments
for each row execute function public.notify_meeting_assignment();
