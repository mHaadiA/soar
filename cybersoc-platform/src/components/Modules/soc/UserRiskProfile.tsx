import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function UserRiskProfile(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="User Risk Profile"
      subtitle="Behavioral risk scoring and suspicious activity by user."
      endpoint="user-risk-profile"
    />
  );
}
