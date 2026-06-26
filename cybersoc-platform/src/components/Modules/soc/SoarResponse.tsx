import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function SoarResponse(props: ShellProps) {
  return <SocWorkspace {...props} title="SOAR and Response" subtitle="Approval-controlled recommendations, exports, and execution audit." endpoint="soar" grafanaHint="SOAR automation" />;
}
