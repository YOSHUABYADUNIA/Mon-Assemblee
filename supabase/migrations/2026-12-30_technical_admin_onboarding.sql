-- Allow active technical administrators to provision congregations and onboard pending users.
-- Technical administrators must still satisfy the application's MFA gate.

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

create or replace function public.can_read_profile(target_profile_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select target_profile_id = auth.uid()
    or public.is_platform_admin()
    or exists (
      select 1 from public.profiles pending
      where pending.id = target_profile_id
        and pending.status = 'pending'
        and pending.congregation_id is null
        and private.is_technical_admin()
    )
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
      select 1 from public.profiles pending
      where pending.id = target_profile_id
        and pending.status = 'pending'
        and pending.congregation_id is null
        and private.is_technical_admin()
    )
    or exists (
      select 1 from public.profiles target
      where target.id = target_profile_id
        and target.congregation_id is not null
        and public.has_congregation_role(target.congregation_id, array['LOCAL_ADMIN'])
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
    if private.is_technical_admin() and old.id <> auth.uid() then
      if old.status <> 'pending'
        or old.congregation_id is not null
        or new.status <> 'active'
        or new.role_id <> 'PROCLAIMER'
        or new.congregation_id is null
        or new.group_id is not null
        or new.email is distinct from old.email
        or new.full_name is distinct from old.full_name
        or new.phone is distinct from old.phone then
        raise exception 'L’administrateur technique peut uniquement rattacher un compte en attente comme proclamateur';
      end if;
    elsif private.is_technical_admin() and old.id = auth.uid()
      and (
        new.congregation_id is distinct from old.congregation_id
        or new.role_id is distinct from old.role_id
        or new.group_id is distinct from old.group_id
        or new.status is distinct from old.status
      ) then
      raise exception 'Un administrateur technique ne peut pas modifier son propre rôle ou rattachement';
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
      raise exception 'Seul un administrateur de plateforme peut attribuer le rôle LOCAL_ADMIN';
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

drop policy if exists congregations_insert on public.congregations;
create policy congregations_insert on public.congregations
for insert to authenticated
with check (public.is_platform_admin() or private.is_technical_admin());

drop policy if exists congregations_select on public.congregations;
create policy congregations_select on public.congregations
for select to authenticated
using (public.is_platform_admin() or private.is_technical_admin() or public.is_congregation_member(id));

drop policy if exists congregations_update on public.congregations;
create policy congregations_update on public.congregations
for update to authenticated
using (public.is_platform_admin() or private.is_technical_admin())
with check (public.is_platform_admin() or private.is_technical_admin());

-- Existing profiles_select/profiles_update policies call the functions replaced above.

drop policy if exists congregations_mfa_enforcement on public.congregations;
create policy congregations_mfa_enforcement on public.congregations
as restrictive for all to authenticated
using (public.mfa_satisfied())
with check (public.mfa_satisfied());
