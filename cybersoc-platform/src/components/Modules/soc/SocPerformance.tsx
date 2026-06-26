import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function SocPerformance(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="SOC Performance"
      subtitle="MTTD, MTTR, and SLA attainment metrics."
      endpoint="soc-performance"
      grafanaHint="Performance trends"
    />
  );
}
