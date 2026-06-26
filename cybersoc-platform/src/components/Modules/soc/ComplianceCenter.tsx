import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function ComplianceCenter(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Compliance Center"
      subtitle="Framework controls, gaps, and readiness status."
      endpoint="compliance"
    />
  );
}
