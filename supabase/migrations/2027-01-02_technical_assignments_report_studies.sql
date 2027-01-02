alter table public.preaching_reports
  add column if not exists bible_studies integer not null default 0 check (bible_studies >= 0);

create or replace function public.can_manage_assignment(target_congregation_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin()
    or private.is_technical_admin()
    or (public.is_congregation_member(target_congregation_id)
      and public.has_congregation_role(target_congregation_id, array['COBE_COORDINATOR', 'LOCAL_ADMIN']));
$$;

drop policy if exists member_functions_select on public.member_functions;
create policy member_functions_select on public.member_functions for select to authenticated
using (public.is_platform_admin() or private.is_technical_admin() or public.is_congregation_member(congregation_id));

drop policy if exists member_assembly_roles_select on public.member_assembly_roles;
create policy member_assembly_roles_select on public.member_assembly_roles for select to authenticated
using (public.is_platform_admin() or private.is_technical_admin() or public.is_congregation_member(congregation_id));

drop policy if exists ministry_assignments_select on public.ministry_assignments;
create policy ministry_assignments_select on public.ministry_assignments for select to authenticated
using (public.is_platform_admin() or private.is_technical_admin() or public.is_congregation_member(congregation_id));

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
      coalesce(p.full_name, '') || ' a envoyé un rapport du ' || new.report_date::text
        || ' : ' || new.hours || ' h, ' || new.bible_studies || ' étude(s)',
      new.id
    from public.profiles p
    where p.congregation_id = new.congregation_id
      and p.role_id = 'SECRETARY'
      and p.status = 'active';
  end if;
  return new;
end;
$$;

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
  if tg_op = 'INSERT' then
    if not public.is_platform_admin() and not private.is_technical_admin() and new.role_id is not null and new.role_id <> 'PROCLAIMER' then
      raise exception 'Un compte ne peut pas s’attribuer un rôle élevé à sa création';
    end if;
    if private.is_technical_admin() and new.role_id in ('TECHNICAL_ADMIN', 'LOCAL_ADMIN') then
      raise exception 'Seul un administrateur de plateforme peut attribuer ce rôle';
    end if;
    if private.is_technical_admin() and new.role_id = 'COBE_COORDINATOR' and new.congregation_id is null then
      raise exception 'Le coordinateur COBE doit appartenir à une assemblée';
    end if;
  end if;
  if tg_op = 'UPDATE' then
    if private.is_technical_admin() and old.id = auth.uid() then
      if new.congregation_id is distinct from old.congregation_id
        or new.role_id is distinct from old.role_id
        or new.group_id is distinct from old.group_id
        or new.status is distinct from old.status then
        raise exception 'Un administrateur technique ne peut pas modifier son propre rôle ou rattachement';
      end if;
    elsif private.is_technical_admin() then
      if old.role_id in ('TECHNICAL_ADMIN', 'LOCAL_ADMIN')
        or exists (select 1 from public.platform_admins pa where pa.user_id = old.id and pa.is_active) then
        raise exception 'Ce compte privilégié ne peut pas être modifié par un administrateur technique';
      end if;
      if new.role_id in ('TECHNICAL_ADMIN', 'LOCAL_ADMIN') then
        raise exception 'Seul un administrateur de plateforme peut attribuer ce rôle';
      end if;
      if new.role_id = 'COBE_COORDINATOR' and new.congregation_id is null then
        raise exception 'Le coordinateur COBE doit appartenir à une assemblée';
      end if;
      if new.status = 'active' and new.congregation_id is not null
        and not exists (select 1 from public.congregations c where c.id = new.congregation_id and c.status = 'active') then
        raise exception 'Le compte actif doit appartenir à une assemblée active';
      end if;
    elsif (
      new.congregation_id is distinct from old.congregation_id
      or new.role_id is distinct from old.role_id
      or new.group_id is distinct from old.group_id
      or new.status is distinct from old.status
    ) then
      if not public.is_platform_admin()
        and not public.has_congregation_role(old.congregation_id, array['LOCAL_ADMIN']) then
        raise exception 'Seul un administrateur local ou technique autorisé peut modifier le rôle ou la congrégation';
      end if;
    end if;
    if new.role_id = 'LOCAL_ADMIN' and not public.is_platform_admin() then
      raise exception 'Seul un administrateur de plateforme peut attribuer ce rôle';
    end if;
    if new.email is distinct from old.email and not public.is_platform_admin() then
      raise exception 'Seul un administrateur technique peut modifier l’e-mail d’un profil';
    end if;
    if new.id = auth.uid() and new.role_id is distinct from old.role_id and not public.is_platform_admin() then
      raise exception 'Vous ne pouvez pas modifier votre propre rôle';
    end if;
    if old.role_id in ('COBE_COORDINATOR', 'LOCAL_ADMIN', 'TECHNICAL_ADMIN')
      and new.role_id is distinct from old.role_id
      and not public.is_platform_admin()
      and not private.is_technical_admin() then
      raise exception 'Seul un administrateur technique peut modifier un compte privilégié';
    end if;
    if new.role_id is distinct from old.role_id and new.role_id is not null
      and new.role_id not in ('PROCLAIMER', 'GROUP_OVERSEER', 'SERVICE_OVERSEER', 'SECRETARY', 'COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN', 'VCM_COORDINATOR', 'TECHNICAL_ADMIN') then
      raise exception 'Les fonctions et attributions se gèrent dans les tables dédiées';
    end if;
  end if;
  if new.congregation_id is not null and new.group_id is not null and not exists (
    select 1 from public.service_groups sg
    where sg.id = new.group_id and sg.congregation_id = new.congregation_id
  ) then
    raise exception 'Le groupe appartient à une autre assemblée';
  end if;
  return new;
end;
$$;
