import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function DrResilience(props: ShellProps) {
  return <SocWorkspace {...props} title="Backup, Restore, and DR Resilience" subtitle="Latest backup, restore drills, RTO/RPO evidence, and resilience queue." endpoint="backup-restore-dr" grafanaHint="Day 28 DR resilience" />;
}
