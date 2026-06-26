import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function PerformanceCapacity(props: ShellProps) {
  return <SocWorkspace {...props} title="Performance, Retention, and Capacity" subtitle="API latency, DB health, capacity forecast, and performance actions." endpoint="performance-retention-capacity" grafanaHint="Day 29 performance capacity" />;
}
