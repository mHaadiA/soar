import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function IdentityAdMonitoring(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Identity / AD Monitoring"
      subtitle="Logon analysis, privileged account monitoring, and identity risks."
      endpoint="identity-ad-monitoring"
    />
  );
}
