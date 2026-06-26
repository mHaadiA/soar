import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function BackupRestoreDr(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Backup / Restore / DR"
      subtitle="Disaster recovery status, backup integrity, and drill history."
      endpoint="backup-restore-dr"
    />
  );
}
