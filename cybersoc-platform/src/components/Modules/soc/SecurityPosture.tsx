import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function SecurityPosture(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Security Posture"
      subtitle="Domain-specific posture scores and improvement plans."
      endpoint="security-posture"
    />
  );
}
