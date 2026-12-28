alter table public.member_functions drop constraint if exists member_functions_member_id_role_id_key;
alter table public.member_functions add constraint member_functions_one_function_per_member unique (member_id);
alter table public.ministry_assignments drop constraint if exists ministry_assignments_member_id_role_id_key;
alter table public.ministry_assignments add constraint ministry_assignments_one_ministry_per_member unique (member_id);

grant insert, update on public.congregations to authenticated;
revoke delete on public.congregations from authenticated;
revoke truncate, trigger, references on public.congregations from authenticated;

create policy congregations_insert on public.congregations for insert to authenticated
with check (public.is_platform_admin());
create policy congregations_update on public.congregations for update to authenticated
using (public.is_platform_admin()) with check (public.is_platform_admin());
