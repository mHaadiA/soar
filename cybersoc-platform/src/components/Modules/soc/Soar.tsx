import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function Soar(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="SOAR"
      subtitle="Orchestrated response recommendations and execution logs."
      endpoint="soar"
    />
  );
}
