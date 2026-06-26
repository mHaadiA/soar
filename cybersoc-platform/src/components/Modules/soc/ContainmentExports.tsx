import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function ContainmentExports(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Containment Exports"
      subtitle="Blocklist and isolation commands for network enforcement."
      endpoint="containment-exports"
    />
  );
}
