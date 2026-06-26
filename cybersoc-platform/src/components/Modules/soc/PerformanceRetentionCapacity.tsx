import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function PerformanceRetentionCapacity(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Performance / Retention / Capacity"
      subtitle="System latency, retention policy, and capacity forecasting."
      endpoint="performance-retention-capacity"
    />
  );
}
