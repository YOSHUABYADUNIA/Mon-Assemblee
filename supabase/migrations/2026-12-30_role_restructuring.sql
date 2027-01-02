alter table public.members add column if not exists address text;
alter table public.members add column if not exists birth_date date;
alter table public.members add column if not exists baptism_date date;

create or replace function public.can_read_member(target_member_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_platform_admin()
    or private.is_technical_admin()
    or exists (
      select 1 from public.members m
      where m.id = target_member_id
        and public.is_congregation_member(m.congregation_id)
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
      public.has_congregation_role(target_congregation_id, array['COBE_COORDINATOR', 'SECRETARY', 'COBE', 'LOCAL_ADMIN'])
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
