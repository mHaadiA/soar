import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function AttackPatterns(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Attack Patterns"
      subtitle="Analysis of identified multi-stage attack chains."
      endpoint="attack-patterns"
    />
  );
}
