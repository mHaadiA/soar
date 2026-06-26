import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function GovernanceCompliance(props: ShellProps) {
  return <SocWorkspace {...props} title="Governance and Compliance" subtitle="Governance cadence, signoffs, evidence packs, and control gaps." endpoint="compliance" grafanaHint="Day 26 compliance evidence" />;
}
