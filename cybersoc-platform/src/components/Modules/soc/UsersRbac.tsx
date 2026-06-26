import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function UsersRbac(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Users / RBAC"
      subtitle="User management, roles, and permission matrix."
      endpoint="users-roles"
    />
  );
}
