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

create or replace function public.can_read_member(target_member_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin()
    or private.is_technical_admin()
    or exists (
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

create or replace function public.can_write_member(target_member_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin()
    or private.is_technical_admin()
    or exists (
      select 1 from public.members m
      where m.id = target_member_id
        and public.is_congregation_member(m.congregation_id)
        and (
          m.user_id = auth.uid()
          or public.has_congregation_role(m.congregation_id, array['COBE_COORDINATOR', 'SECRETARY', 'LOCAL_ADMIN'])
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
  select (
    (public.is_platform_admin() or private.is_technical_admin())
    and exists (
      select 1 from public.congregations c
      where c.id = target_congregation_id and c.status = 'active'
    )
  ) or (
    public.is_congregation_member(target_congregation_id)
    and not public.has_congregation_role(target_congregation_id, array['PROCLAIMER'])
    and (
      public.has_congregation_role(target_congregation_id, array['COBE_COORDINATOR', 'SECRETARY', 'LOCAL_ADMIN'])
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
    )
  );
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
    if not public.is_platform_admin() and new.role_id is not null and new.role_id <> 'PROCLAIMER' then
      raise exception 'Un compte ne peut pas s’attribuer un rôle élevé à sa création';
    end if;
    if private.is_technical_admin() and new.role_id is not null
      and new.role_id not in ('PROCLAIMER', 'COBE_COORDINATOR') then
      raise exception 'L’administrateur technique ne peut attribuer que les rôles PROCLAIMER ou COBE_COORDINATOR';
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
      if new.role_id is distinct from old.role_id and new.role_id is distinct from 'COBE_COORDINATOR' then
        raise exception 'L’administrateur technique ne peut attribuer que le rôle de coordinateur COBE';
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
      and not public.is_platform_admin() then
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

drop policy if exists congregation_isolation on public.members;
create policy congregation_isolation on public.members
as restrictive for all to authenticated
using (public.is_platform_admin() or private.is_technical_admin() or public.is_congregation_member(congregation_id))
with check (public.is_platform_admin() or private.is_technical_admin() or public.is_congregation_member(congregation_id));

drop policy if exists members_delete on public.members;
create policy members_delete on public.members
for delete to authenticated
using (public.is_platform_admin() or private.is_technical_admin() or public.has_congregation_role(congregation_id, array['LOCAL_ADMIN', 'COBE_COORDINATOR', 'SECRETARY']));

drop policy if exists profiles_delete on public.profiles;
create policy profiles_delete on public.profiles
for delete to authenticated
using (
  (public.is_platform_admin() and not private.is_technical_admin())
  or (
    private.is_technical_admin()
    and id <> auth.uid()
    and not exists (
      select 1 from public.profiles target
      where target.id = profiles.id
        and target.role_id in ('TECHNICAL_ADMIN', 'LOCAL_ADMIN')
    )
    and not exists (
      select 1 from public.platform_admins pa
      where pa.user_id = profiles.id and pa.is_active
    )
  )
);
