alter table public.roles add column if not exists category text not null default 'access';
alter table public.roles add column if not exists parent_role_id text references public.roles(id) on delete set null;
alter table public.roles add column if not exists is_adjoint boolean not null default false;
alter table public.roles drop constraint if exists roles_category_check;
alter table public.roles add constraint roles_category_check check (category in ('access', 'function', 'assembly', 'ministry'));

update public.roles set category = 'assembly', parent_role_id = null, is_adjoint = false, is_appointed = true
where id in ('COBE', 'COBE_COORDINATOR', 'SECRETARY', 'VCM_COORDINATOR', 'SERVICE_OVERSEER');
update public.roles set category = 'access', parent_role_id = null, is_adjoint = false
where id in ('PROCLAIMER', 'GROUP_OVERSEER', 'LOCAL_ADMIN', 'TECHNICAL_ADMIN');

insert into public.roles (id, label_fr, is_appointed, category, parent_role_id, is_adjoint) values
  ('ANCIEN', 'Ancien', true, 'function', null, false),
  ('ASSISTANT_MINISTERIEL', 'Assistant ministériel', true, 'function', null, false),
  ('COMPTABLE', 'Comptable', true, 'assembly', null, false),
  ('VERIFICATEUR', 'Vérificateur', true, 'assembly', null, false),
  ('CAISSIER', 'Caissier', true, 'assembly', null, false),
  ('ACCUEIL', 'Responsable chargé d’accueil', true, 'assembly', null, false),
  ('PROPRETE_SALLE', 'Responsable chargé de la propreté de la salle du Royaume', true, 'assembly', null, false),
  ('TOUR_GARDE', 'Conducteur de la Tour de garde', true, 'assembly', null, false),
  ('PUBLICATIONS', 'Responsable chargé des publications', true, 'assembly', null, false),
  ('SONORISATION', 'Responsable chargé de la sonorisation', true, 'assembly', null, false),
  ('MISSIONNAIRE', 'Missionnaire', true, 'ministry', null, false),
  ('PIONNIER_SPECIAL', 'Pionnier spécial', true, 'ministry', null, false),
  ('PIONNIER_PERMANENT', 'Pionnier permanent', true, 'ministry', null, false),
  ('PIONNIER_AUXILIAIRE', 'Pionnier auxiliaire', true, 'ministry', null, false),
  ('PROCLAIMER_NON_BAPTISE', 'Proclamateur non baptisé', true, 'ministry', null, false)
on conflict (id) do update set
  label_fr = excluded.label_fr,
  is_appointed = excluded.is_appointed,
  category = excluded.category,
  parent_role_id = excluded.parent_role_id,
  is_adjoint = excluded.is_adjoint;

insert into public.roles (id, label_fr, is_appointed, category, parent_role_id, is_adjoint) values
  ('COBE_ADJOINT', 'Adjoint des anciens', true, 'assembly', 'COBE', true),
  ('COBE_COORDINATOR_ADJOINT', 'Adjoint du coordinateur des anciens', true, 'assembly', 'COBE_COORDINATOR', true),
  ('SECRETAIRE_ADJOINT', 'Adjointe ou adjoint du Secrétaire', true, 'assembly', 'SECRETARY', true),
  ('VCM_COORDINATOR_ADJOINT', 'Adjoint du responsable VCM', true, 'assembly', 'VCM_COORDINATOR', true),
  ('SERVICE_OVERSEER_ADJOINT', 'Adjoint du responsable de service', true, 'assembly', 'SERVICE_OVERSEER', true),
  ('COMPTABLE_ADJOINT', 'Adjoint du comptable', true, 'assembly', 'COMPTABLE', true),
  ('VERIFICATEUR_ADJOINT', 'Adjoint du vérificateur', true, 'assembly', 'VERIFICATEUR', true),
  ('CAISSIER_ADJOINT', 'Adjoint du caissier', true, 'assembly', 'CAISSIER', true),
  ('ACCUEIL_ADJOINT', 'Adjoint du responsable chargé d’accueil', true, 'assembly', 'ACCUEIL', true),
  ('PROPRETE_SALLE_ADJOINT', 'Adjoint du responsable de la propreté de la salle', true, 'assembly', 'PROPRETE_SALLE', true),
  ('TOUR_GARDE_ADJOINT', 'Adjoint du conducteur de la Tour de garde', true, 'assembly', 'TOUR_GARDE', true),
  ('PUBLICATIONS_ADJOINT', 'Adjoint du responsable chargé des publications', true, 'assembly', 'PUBLICATIONS', true),
  ('SONORISATION_ADJOINT', 'Adjoint du responsable chargé de la sonorisation', true, 'assembly', 'SONORISATION', true)
on conflict (id) do update set
  label_fr = excluded.label_fr,
  is_appointed = excluded.is_appointed,
  category = excluded.category,
  parent_role_id = excluded.parent_role_id,
  is_adjoint = excluded.is_adjoint;

delete from public.members where user_id in (select id from public.profiles where role_id = 'TECHNICAL_ADMIN');
update public.profiles set congregation_id = null, group_id = null where role_id = 'TECHNICAL_ADMIN';
alter table public.profiles drop constraint if exists profiles_technical_admin_no_congregation;
alter table public.profiles add constraint profiles_technical_admin_no_congregation
  check (role_id <> 'TECHNICAL_ADMIN' or (congregation_id is null and group_id is null));

create or replace function public.enforce_profile_security()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' and new.role_id = 'TECHNICAL_ADMIN'
    and (new.congregation_id is not null or new.group_id is not null) then
    raise exception 'Un administrateur technique ne peut appartenir à aucune assemblée';
  end if;
  if tg_op = 'UPDATE' and (new.role_id = 'TECHNICAL_ADMIN' or old.role_id = 'TECHNICAL_ADMIN')
    and (new.congregation_id is not null or new.group_id is not null) then
    raise exception 'Un administrateur technique ne peut appartenir à aucune assemblée';
  end if;
  if tg_op = 'UPDATE' and (new.role_id = 'TECHNICAL_ADMIN' or old.role_id = 'TECHNICAL_ADMIN')
    and exists (select 1 from public.members m where m.user_id = new.id) then
    raise exception 'Un administrateur technique ne peut pas être lié à une fiche membre';
  end if;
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
    if new.role_id is distinct from old.role_id and new.role_id is not null
      and new.role_id not in ('PROCLAIMER', 'GROUP_OVERSEER', 'SERVICE_OVERSEER', 'SECRETARY', 'COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN', 'VCM_COORDINATOR', 'TECHNICAL_ADMIN') then
      raise exception 'Les fonctions et attributions se gèrent dans les tables dédiées';
    end if;
    if new.role_id is distinct from old.role_id then
      if public.is_platform_admin() then
        if new.role_id <> 'COBE_COORDINATOR' then
          raise exception 'L’administrateur technique ne peut attribuer que le rôle de coordinateur COBE';
        end if;
        if new.congregation_id is null then
          raise exception 'Le coordinateur COBE doit appartenir à une assemblée';
        end if;
      else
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

create table if not exists public.member_functions (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  member_id text not null references public.members(id) on delete cascade,
  member_name text not null default '',
  role_id text not null references public.roles(id) on delete cascade,
  assigned_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (member_id, role_id)
);

create table if not exists public.member_assembly_roles (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  member_id text not null references public.members(id) on delete cascade,
  member_name text not null default '',
  role_id text not null references public.roles(id) on delete cascade,
  adjoint_member_id text references public.members(id) on delete set null,
  adjoint_member_name text,
  assigned_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (member_id, role_id)
);

create table if not exists public.ministry_assignments (
  id text primary key,
  congregation_id uuid not null references public.congregations(id) on delete cascade,
  member_id text not null references public.members(id) on delete cascade,
  member_name text not null default '',
  role_id text not null references public.roles(id) on delete cascade,
  assigned_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (member_id, role_id)
);

create index if not exists member_functions_congregation_idx on public.member_functions(congregation_id);
create index if not exists member_assembly_roles_congregation_idx on public.member_assembly_roles(congregation_id);
create index if not exists ministry_assignments_congregation_idx on public.ministry_assignments(congregation_id);

create or replace function public.can_manage_assignment(target_congregation_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_congregation_member(target_congregation_id)
    and public.has_congregation_role(target_congregation_id, array['COBE_COORDINATOR', 'LOCAL_ADMIN']);
$$;

create or replace function public.prevent_technical_admin_membership()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.user_id is not null and exists (
    select 1 from public.profiles p
    where p.id = new.user_id and p.role_id = 'TECHNICAL_ADMIN'
  ) then
    raise exception 'Un administrateur technique ne peut pas être lié à une fiche membre';
  end if;
  return new;
end;
$$;

drop trigger if exists members_prevent_technical_admin on public.members;
create trigger members_prevent_technical_admin
before insert or update on public.members
for each row execute function public.prevent_technical_admin_membership();

create or replace function public.enforce_assignment_integrity()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_member_name text;
  v_adjoint_name text;
  v_category text;
  v_is_adjoint boolean;
begin
  if tg_op = 'UPDATE' and new.congregation_id is distinct from old.congregation_id then
    raise exception 'La congrégation d’une attribution ne peut pas être modifiée';
  end if;
  if auth.uid() is null then
    return new;
  end if;
  select m.payload->>'name' into v_member_name from public.members m
  where m.id = new.member_id and m.congregation_id = new.congregation_id;
  if not found then
    raise exception 'Le membre appartient à une autre congrégation';
  end if;
  new.member_name := coalesce(v_member_name, '');
  select r.category, r.is_adjoint into v_category, v_is_adjoint from public.roles r where r.id = new.role_id;
  if not found then
    raise exception 'Le rôle est introuvable';
  end if;
  if tg_table_name = 'member_functions' and v_category <> 'function' then
    raise exception 'Le rôle choisi n’est pas une fonction';
  end if;
  if tg_table_name = 'ministry_assignments' and v_category <> 'ministry' then
    raise exception 'Le rôle choisi n’est pas une attribution de prédication';
  end if;
  if tg_table_name = 'member_assembly_roles' then
    if v_category <> 'assembly' then
      raise exception 'Le rôle choisi n’est pas un rôle d’assemblée';
    end if;
    if v_is_adjoint then
      new.adjoint_member_id := null;
      new.adjoint_member_name := null;
    else
      if new.adjoint_member_id is null then
        raise exception 'Chaque rôle d’assemblée doit avoir un adjoint';
      end if;
      if new.adjoint_member_id = new.member_id then
        raise exception 'Le membre et son adjoint doivent être différents';
      end if;
      select m.payload->>'name' into v_adjoint_name from public.members m
      where m.id = new.adjoint_member_id and m.congregation_id = new.congregation_id;
      if not found then
        raise exception 'L’adjoint appartient à une autre congrégation';
      end if;
      new.adjoint_member_name := coalesce(v_adjoint_name, '');
    end if;
  end if;
  if tg_op = 'INSERT' then
    new.assigned_by := auth.uid();
  elsif new.assigned_by is distinct from old.assigned_by then
    new.assigned_by := old.assigned_by;
  end if;
  return new;
end;
$$;

do $$
declare
  r record;
begin
  for r in select unnest(array['member_functions', 'member_assembly_roles', 'ministry_assignments']) as table_name loop
    execute format('drop trigger if exists assignment_integrity on public.%I', r.table_name);
    execute format('create trigger assignment_integrity before insert or update on public.%I for each row execute function public.enforce_assignment_integrity()', r.table_name);
    execute format('drop trigger if exists assignment_updated_at on public.%I', r.table_name);
    execute format('create trigger assignment_updated_at before update on public.%I for each row execute function public.set_updated_at()', r.table_name);
    execute format('drop trigger if exists assignment_audit on public.%I', r.table_name);
    execute format('create trigger assignment_audit after insert or update or delete on public.%I for each row execute function public.audit_main_data()', r.table_name);
    execute format('alter table public.%I enable row level security', r.table_name);
    execute format('revoke all on public.%I from anon', r.table_name);
    execute format('grant select, insert, update, delete on public.%I to authenticated, service_role', r.table_name);
  end loop;
end;
$$;

create policy member_functions_select on public.member_functions for select to authenticated
using (public.is_congregation_member(congregation_id));
create policy member_functions_insert on public.member_functions for insert to authenticated
with check (public.can_manage_assignment(congregation_id));
create policy member_functions_update on public.member_functions for update to authenticated
using (public.can_manage_assignment(congregation_id)) with check (public.can_manage_assignment(congregation_id));
create policy member_functions_delete on public.member_functions for delete to authenticated
using (public.can_manage_assignment(congregation_id));

create policy member_assembly_roles_select on public.member_assembly_roles for select to authenticated
using (public.is_congregation_member(congregation_id));
create policy member_assembly_roles_insert on public.member_assembly_roles for insert to authenticated
with check (public.can_manage_assignment(congregation_id));
create policy member_assembly_roles_update on public.member_assembly_roles for update to authenticated
using (public.can_manage_assignment(congregation_id)) with check (public.can_manage_assignment(congregation_id));
create policy member_assembly_roles_delete on public.member_assembly_roles for delete to authenticated
using (public.can_manage_assignment(congregation_id));

create policy ministry_assignments_select on public.ministry_assignments for select to authenticated
using (public.is_congregation_member(congregation_id));
create policy ministry_assignments_insert on public.ministry_assignments for insert to authenticated
with check (public.can_manage_assignment(congregation_id));
create policy ministry_assignments_update on public.ministry_assignments for update to authenticated
using (public.can_manage_assignment(congregation_id)) with check (public.can_manage_assignment(congregation_id));
create policy ministry_assignments_delete on public.ministry_assignments for delete to authenticated
using (public.can_manage_assignment(congregation_id));

do $$
declare
  r record;
begin
  for r in select unnest(array['member_functions', 'member_assembly_roles', 'ministry_assignments']) as table_name loop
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
      'enforce_profile_security', 'can_manage_assignment', 'prevent_technical_admin_membership',
      'enforce_assignment_integrity'
    ) loop
    execute format('revoke all on function %s from public', r.signature);
    execute format('grant execute on function %s to authenticated, service_role', r.signature);
  end loop;
end;
$$;
