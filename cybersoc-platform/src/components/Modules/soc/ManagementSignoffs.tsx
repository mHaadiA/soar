import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function ManagementSignoffs(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Management Signoffs"
      subtitle="Review and sign-off for critical SOC governance events."
      endpoint="management-signoffs"
    />
  );
}
