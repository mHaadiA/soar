import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function ResponseQueue(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Response Queue"
      subtitle="Pending manual approval gates for automated actions."
      endpoint="response-queue"
    />
  );
}
