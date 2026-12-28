create or replace function public.can_create_member(target_congregation_id uuid, target_user_id uuid, target_group_id uuid, target_role text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id)
    and not public.has_congregation_role(target_congregation_id, array['PROCLAIMER'])
    and (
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

create or replace function public.can_read_member(target_member_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.members m
    where m.id = target_member_id
      and public.is_congregation_member(m.congregation_id)
      and (
        m.user_id = auth.uid()
        or public.has_congregation_role(m.congregation_id, array['SECRETARY', 'COBE', 'COBE_COORDINATOR', 'VCM_COORDINATOR', 'SERVICE_OVERSEER', 'LOCAL_ADMIN'])
        or (
          m.group_id is not null
          and public.has_congregation_role(m.congregation_id, array['GROUP_OVERSEER'])
          and public.is_group_overseer(m.group_id)
        )
      )
  );
$$;

create table if not exists public.assembly_publications (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  author_user_id uuid not null references public.profiles(id) on delete cascade,
  author_name text not null,
  author_role text not null,
  title text not null,
  content text not null,
  published_at timestamptz not null default now(),
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.assembly_requests (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  member_id text not null references public.members(id) on delete cascade,
  member_name text not null default '',
  author_user_id uuid not null references public.profiles(id) on delete cascade,
  author_name text not null,
  request_type text not null check (request_type in ('publication', 'avis')),
  title text not null,
  content text not null,
  status text not null default 'En attente' check (status in ('En attente', 'En cours', 'Résolu', 'Rejeté')),
  response text,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.territories (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  member_id text references public.members(id) on delete set null,
  member_name text,
  code text not null,
  name text not null,
  area text,
  assigned_date date,
  due_date date,
  progress integer not null default 0 check (progress between 0 and 100),
  status text not null default 'Libre',
  notes text,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists assembly_publications_congregation_idx on public.assembly_publications(congregation_id);
create index if not exists assembly_requests_congregation_idx on public.assembly_requests(congregation_id);
create index if not exists assembly_requests_member_idx on public.assembly_requests(member_id);
create index if not exists territories_congregation_idx on public.territories(congregation_id);
create index if not exists territories_member_idx on public.territories(member_id);

create or replace function public.can_publish_assembly_content(target_congregation_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id)
    and public.has_congregation_role(target_congregation_id, array['COBE_COORDINATOR', 'SECRETARY', 'VCM_COORDINATOR', 'SERVICE_OVERSEER', 'COBE', 'LOCAL_ADMIN']);
$$;

create or replace function public.can_read_assembly_publication(target_publication_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.assembly_publications ap
    where ap.id = target_publication_id
      and public.is_congregation_member(ap.congregation_id)
  );
$$;

create or replace function public.can_create_assembly_publication(target_congregation_id uuid, target_author_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.can_publish_assembly_content(target_congregation_id)
    and target_author_id = auth.uid();
$$;

create or replace function public.can_write_assembly_publication(target_publication_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.assembly_publications ap
    where ap.id = target_publication_id
      and public.can_publish_assembly_content(ap.congregation_id)
      and (
        ap.author_user_id = auth.uid()
        or public.has_congregation_role(ap.congregation_id, array['LOCAL_ADMIN'])
      )
  );
$$;

create or replace function public.can_read_assembly_request(target_request_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.assembly_requests ar
    where ar.id = target_request_id
      and public.is_congregation_member(ar.congregation_id)
      and (
        ar.author_user_id = auth.uid()
        or ar.request_type = 'avis'
        or public.can_publish_assembly_content(ar.congregation_id)
      )
  );
$$;

create or replace function public.can_create_assembly_request(target_congregation_id uuid, target_member_id text, target_author_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id)
    and target_author_id = auth.uid()
    and exists (
      select 1 from public.members m
      where m.id = target_member_id
        and m.congregation_id = target_congregation_id
        and m.user_id = auth.uid()
    );
$$;

create or replace function public.can_write_assembly_request(target_request_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.assembly_requests ar
    where ar.id = target_request_id
      and public.can_publish_assembly_content(ar.congregation_id)
  );
$$;

create or replace function public.can_read_territory(target_territory_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.territories t
    left join public.members m on m.id = t.member_id
    where t.id = target_territory_id
      and public.is_congregation_member(t.congregation_id)
      and (
        m.user_id = auth.uid()
        or public.has_congregation_role(t.congregation_id, array['SERVICE_OVERSEER', 'LOCAL_ADMIN'])
      )
  );
$$;

create or replace function public.can_create_territory(target_congregation_id uuid, target_member_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id)
    and public.has_congregation_role(target_congregation_id, array['SERVICE_OVERSEER', 'LOCAL_ADMIN'])
    and (
      target_member_id is null
      or exists (
        select 1 from public.members m
        where m.id = target_member_id
          and m.congregation_id = target_congregation_id
      )
    );
$$;

create or replace function public.can_write_territory(target_territory_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.territories t
    where t.id = target_territory_id
      and public.is_congregation_member(t.congregation_id)
      and public.has_congregation_role(t.congregation_id, array['SERVICE_OVERSEER', 'LOCAL_ADMIN'])
  );
$$;

create or replace function public.enforce_assembly_integrity()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_profile public.profiles%rowtype;
  v_member_name text;
begin
  if auth.uid() is null then
    return new;
  end if;
  if tg_op = 'UPDATE' and new.congregation_id is distinct from old.congregation_id then
    raise exception 'La congrégation d’une donnée ne peut pas être modifiée';
  end if;
  if tg_table_name = 'assembly_publications' then
    if tg_op = 'INSERT' then
      select * into v_profile from public.profiles p
      where p.id = auth.uid() and p.congregation_id = new.congregation_id and p.status = 'active';
      if not found then
        raise exception 'L’auteur appartient à une autre congrégation';
      end if;
      new.author_user_id := auth.uid();
      new.author_name := v_profile.full_name;
      new.author_role := v_profile.role_id;
    else
      if new.author_user_id is distinct from old.author_user_id then
        raise exception 'L’auteur d’une publication ne peut pas être modifié';
      end if;
      new.author_name := old.author_name;
      new.author_role := old.author_role;
    end if;
    new.payload := new.payload || jsonb_build_object(
      'id', new.id,
      'authorUserId', new.author_user_id,
      'authorName', new.author_name,
      'authorRole', new.author_role,
      'publishedAt', new.published_at
    );
  elsif tg_table_name = 'assembly_requests' then
    if not exists (
      select 1 from public.members m
      where m.id = new.member_id and m.congregation_id = new.congregation_id
    ) then
      raise exception 'Le membre appartient à une autre congrégation';
    end if;
    select m.payload->>'name' into v_member_name from public.members m
    where m.id = new.member_id and m.congregation_id = new.congregation_id;
    if tg_op = 'INSERT' then
      select * into v_profile from public.profiles p
      where p.id = auth.uid() and p.congregation_id = new.congregation_id and p.status = 'active';
      if not found then
        raise exception 'L’auteur appartient à une autre congrégation';
      end if;
      if not exists (
        select 1 from public.members m
        where m.id = new.member_id and m.user_id = auth.uid()
      ) then
        raise exception 'Vous ne pouvez créer une demande que pour votre propre membre';
      end if;
      new.author_user_id := auth.uid();
      new.author_name := v_profile.full_name;
      new.member_name := coalesce(v_member_name, '');
    else
      if new.member_id is distinct from old.member_id
        or new.author_user_id is distinct from old.author_user_id
        or new.request_type is distinct from old.request_type then
        raise exception 'Le membre, l’auteur ou le type d’une demande ne peut pas être modifié';
      end if;
      new.author_name := old.author_name;
      new.member_name := coalesce(v_member_name, old.member_name, '');
    end if;
    new.payload := new.payload || jsonb_build_object(
      'id', new.id,
      'memberId', new.member_id,
      'memberName', new.member_name,
      'authorUserId', new.author_user_id,
      'authorName', new.author_name,
      'requestType', new.request_type
    );
  elsif tg_table_name = 'territories' then
    if new.member_id is null then
      new.member_name := null;
    else
      if not exists (
        select 1 from public.members m
        where m.id = new.member_id and m.congregation_id = new.congregation_id
      ) then
        raise exception 'Le membre appartient à une autre congrégation';
      end if;
      select m.payload->>'name' into v_member_name from public.members m
      where m.id = new.member_id and m.congregation_id = new.congregation_id;
      new.member_name := coalesce(v_member_name, new.member_name, '');
    end if;
    new.payload := new.payload || jsonb_build_object(
      'id', new.id,
      'memberId', new.member_id,
      'memberName', new.member_name,
      'assignedDate', new.assigned_date,
      'dueDate', new.due_date
    );
  end if;
  return new;
end;
$$;

do $$
declare
  r record;
begin
  for r in select unnest(array['assembly_publications', 'assembly_requests', 'territories']) as table_name loop
    execute format('drop trigger if exists assembly_integrity on public.%I', r.table_name);
    execute format('create trigger assembly_integrity before insert or update on public.%I for each row execute function public.enforce_assembly_integrity()', r.table_name);
    execute format('drop trigger if exists assembly_updated_at on public.%I', r.table_name);
    execute format('create trigger assembly_updated_at before update on public.%I for each row execute function public.set_updated_at()', r.table_name);
    execute format('drop trigger if exists assembly_audit on public.%I', r.table_name);
    execute format('create trigger assembly_audit after insert or update or delete on public.%I for each row execute function public.audit_main_data()', r.table_name);
    execute format('alter table public.%I enable row level security', r.table_name);
    execute format('revoke all on public.%I from anon', r.table_name);
    execute format('grant select, insert, update, delete on public.%I to authenticated, service_role', r.table_name);
  end loop;
end;
$$;

create policy assembly_publications_select on public.assembly_publications for select to authenticated
using (public.can_read_assembly_publication(id));
create policy assembly_publications_insert on public.assembly_publications for insert to authenticated
with check (public.can_create_assembly_publication(congregation_id, author_user_id));
create policy assembly_publications_update on public.assembly_publications for update to authenticated
using (public.can_write_assembly_publication(id)) with check (public.can_write_assembly_publication(id));
create policy assembly_publications_delete on public.assembly_publications for delete to authenticated
using (public.can_write_assembly_publication(id));

create policy assembly_requests_select on public.assembly_requests for select to authenticated
using (public.can_read_assembly_request(id));
create policy assembly_requests_insert on public.assembly_requests for insert to authenticated
with check (public.can_create_assembly_request(congregation_id, member_id, author_user_id));
create policy assembly_requests_update on public.assembly_requests for update to authenticated
using (public.can_write_assembly_request(id)) with check (public.can_write_assembly_request(id));
create policy assembly_requests_delete on public.assembly_requests for delete to authenticated
using (public.can_write_assembly_request(id));

create policy territories_select on public.territories for select to authenticated
using (public.can_read_territory(id));
create policy territories_insert on public.territories for insert to authenticated
with check (public.can_create_territory(congregation_id, member_id));
create policy territories_update on public.territories for update to authenticated
using (public.can_write_territory(id)) with check (public.can_write_territory(id));
create policy territories_delete on public.territories for delete to authenticated
using (public.can_write_territory(id));

do $$
declare
  r record;
begin
  for r in select unnest(array['assembly_publications', 'assembly_requests', 'territories']) as table_name loop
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
      'can_create_member', 'can_read_member', 'can_publish_assembly_content',
      'can_read_assembly_publication', 'can_create_assembly_publication', 'can_write_assembly_publication',
      'can_read_assembly_request', 'can_create_assembly_request', 'can_write_assembly_request',
      'can_read_territory', 'can_create_territory', 'can_write_territory',
      'enforce_assembly_integrity'
    ) loop
    execute format('revoke all on function %s from public', r.signature);
    execute format('grant execute on function %s to authenticated, service_role', r.signature);
  end loop;
end;
$$;
