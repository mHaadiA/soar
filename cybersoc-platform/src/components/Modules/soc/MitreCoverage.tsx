import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function MitreCoverage(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="MITRE Coverage"
      subtitle="Tactic and technique coverage across detection rules."
      endpoint="mitre-coverage"
    />
  );
}
