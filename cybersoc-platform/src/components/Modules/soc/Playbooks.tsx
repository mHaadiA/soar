import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function Playbooks(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Playbooks"
      subtitle="Library of automated response workflows and logic."
      endpoint="playbooks"
    />
  );
}
