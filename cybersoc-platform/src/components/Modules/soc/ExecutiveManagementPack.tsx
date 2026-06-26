import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function ExecutiveManagementPack(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Executive Management Pack"
      subtitle="Board-ready scorecards and management decisions."
      endpoint="executive-management-pack"
    />
  );
}
