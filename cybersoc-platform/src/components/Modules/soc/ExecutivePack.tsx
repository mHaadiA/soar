import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function ExecutivePack(props: ShellProps) {
  return <SocWorkspace {...props} title="Executive Management Pack" subtitle="CIO/CISO scorecards, decisions, and board-ready report register." endpoint="executive-management-pack" grafanaHint="Day 27 executive management" />;
}
