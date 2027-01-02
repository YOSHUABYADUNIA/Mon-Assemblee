create table if not exists public.assistant_function_entries (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  function_type text not null check (function_type in ('ACCUEIL', 'SONORISATION', 'PROPRETE_SALLE', 'PUBLICATIONS', 'COMPTABLE')),
  member_id text references public.members(id) on delete set null,
  assignee_user_id uuid references public.profiles(id) on delete set null,
  group_id uuid references public.service_groups(id) on delete set null,
  group_name text,
  entry_date date not null,
  title text not null,
  status text not null default 'Programmé',
  payload jsonb not null default '{}'::jsonb,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.assistant_function_entries enable row level security;

create index if not exists assistant_function_entries_congregation_idx on public.assistant_function_entries(congregation_id, function_type);
create index if not exists assistant_function_entries_member_idx on public.assistant_function_entries(member_id);

create or replace function public.has_assistant_function(target_congregation_id uuid, target_function text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id) and exists (
    select 1 from public.member_functions mf
    join public.members m on m.id = mf.member_id
    where mf.congregation_id = target_congregation_id
      and m.congregation_id = target_congregation_id
      and mf.role_id = target_function
      and m.user_id = auth.uid()
  );
$$;

create or replace function public.can_read_assistant_function_entry(target_entry_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin()
    or private.is_technical_admin()
    or exists (
      select 1 from public.assistant_function_entries e
      where e.id = target_entry_id
        and public.is_congregation_member(e.congregation_id)
        and (
          public.has_assistant_function(e.congregation_id, e.function_type)
          or public.has_congregation_role(e.congregation_id, array['COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
          or (
            e.function_type in ('PUBLICATIONS', 'COMPTABLE')
            and public.has_congregation_role(e.congregation_id, array['SECRETARY'])
          )
        )
    );
$$;

create or replace function public.can_create_assistant_function_entry(target_congregation_id uuid, target_function text)
returns boolean language sql stable security definer set search_path = '' as $$
  select (
    (public.is_platform_admin() or private.is_technical_admin())
    and exists (select 1 from public.congregations c where c.id = target_congregation_id and c.status = 'active')
  ) or (
    public.is_congregation_member(target_congregation_id)
    and (
      public.has_assistant_function(target_congregation_id, target_function)
      or public.has_congregation_role(target_congregation_id, array['COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
      or (
        target_function in ('PUBLICATIONS', 'COMPTABLE')
        and public.has_congregation_role(target_congregation_id, array['SECRETARY'])
      )
    )
  );
$$;

create or replace function public.can_write_assistant_function_entry(target_entry_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin()
    or private.is_technical_admin()
    or exists (
      select 1 from public.assistant_function_entries e
      where e.id = target_entry_id
        and public.is_congregation_member(e.congregation_id)
        and (
          public.has_assistant_function(e.congregation_id, e.function_type)
          or public.has_congregation_role(e.congregation_id, array['COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN'])
          or (
            e.function_type in ('PUBLICATIONS', 'COMPTABLE')
            and public.has_congregation_role(e.congregation_id, array['SECRETARY'])
          )
        )
    );
$$;

create or replace function public.enforce_assistant_function_entry_integrity()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if tg_op = 'UPDATE' and (
    new.congregation_id is distinct from old.congregation_id
    or new.function_type is distinct from old.function_type
  ) then
    raise exception 'L’assemblée ou le type de fonction ne peut pas être modifié';
  end if;
  if new.member_id is not null and not exists (
    select 1 from public.members m
    where m.id = new.member_id and m.congregation_id = new.congregation_id
  ) then
    raise exception 'Le membre appartient à une autre assemblée';
  end if;
  if new.assignee_user_id is not null and not exists (
    select 1 from public.profiles p
    where p.id = new.assignee_user_id
      and p.congregation_id = new.congregation_id
      and p.status = 'active'
  ) then
    raise exception 'Le destinataire appartient à une autre assemblée';
  end if;
  if new.group_id is not null and not exists (
    select 1 from public.service_groups sg
    where sg.id = new.group_id and sg.congregation_id = new.congregation_id
  ) then
    raise exception 'Le groupe appartient à une autre assemblée';
  end if;
  return new;
end;
$$;

revoke all on function public.has_assistant_function(uuid, text) from public, anon;
revoke all on function public.can_read_assistant_function_entry(text) from public, anon;
revoke all on function public.can_create_assistant_function_entry(uuid, text) from public, anon;
revoke all on function public.can_write_assistant_function_entry(text) from public, anon;
grant execute on function public.has_assistant_function(uuid, text) to authenticated, service_role;
grant execute on function public.can_read_assistant_function_entry(text) to authenticated, service_role;
grant execute on function public.can_create_assistant_function_entry(uuid, text) to authenticated, service_role;
grant execute on function public.can_write_assistant_function_entry(text) to authenticated, service_role;

revoke all on public.assistant_function_entries from anon;
grant select, insert, update, delete on public.assistant_function_entries to authenticated, service_role;

create policy assistant_entries_select on public.assistant_function_entries for select to authenticated
using (public.can_read_assistant_function_entry(id));
create policy assistant_entries_insert on public.assistant_function_entries for insert to authenticated
with check (public.can_create_assistant_function_entry(congregation_id, function_type));
create policy assistant_entries_update on public.assistant_function_entries for update to authenticated
using (public.can_write_assistant_function_entry(id)) with check (public.can_write_assistant_function_entry(id));
create policy assistant_entries_delete on public.assistant_function_entries for delete to authenticated
using (public.can_write_assistant_function_entry(id));

create policy congregation_isolation on public.assistant_function_entries
as restrictive for all to authenticated
using (public.is_platform_admin() or private.is_technical_admin() or public.is_congregation_member(congregation_id))
with check (public.is_platform_admin() or private.is_technical_admin() or public.is_congregation_member(congregation_id));
create policy mfa_enforcement on public.assistant_function_entries
as restrictive for all to authenticated
using (public.mfa_satisfied()) with check (public.mfa_satisfied());

drop trigger if exists assistant_entries_integrity on public.assistant_function_entries;
create trigger assistant_entries_integrity before insert or update on public.assistant_function_entries
for each row execute function public.enforce_assistant_function_entry_integrity();
drop trigger if exists assistant_entries_updated_at on public.assistant_function_entries;
create trigger assistant_entries_updated_at before update on public.assistant_function_entries
for each row execute function public.set_updated_at();
