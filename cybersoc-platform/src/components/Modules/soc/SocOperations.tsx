import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function SocOperations(props: ShellProps) {
  return <SocWorkspace {...props} title="SOC Operations" subtitle="Live queues for alerts, incidents, SLA, and shift operations." endpoint="priority-queues" grafanaHint="Day 21 steady-state SOC operations" />;
}
