import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function AuditEvidence(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Audit Evidence"
      subtitle="Collected evidence packages for regulatory compliance."
      endpoint="audit-evidence"
    />
  );
}
