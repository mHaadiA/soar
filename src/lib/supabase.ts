import { createClient } from '@supabase/supabase-js';

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY;

type SupabaseQueryResult = Promise<{ data: []; error: null }>;

function isValidSupabaseUrl(value: unknown): value is string {
  if (typeof value !== 'string') {
    return false;
  }

  try {
    const url = new URL(value);
    return url.protocol === 'https:' || url.protocol === 'http:';
  } catch {
    return false;
  }
}

function createNoopSupabaseClient() {
  const noopResult = Promise.resolve({ data: [], error: null }) as SupabaseQueryResult;
  const query = {
    order() {
      return query;
    },
    limit() {
      return query;
    },
    then: noopResult.then.bind(noopResult),
    catch: noopResult.catch.bind(noopResult),
    finally: noopResult.finally.bind(noopResult)
  };

  return {
    from() {
      return {
        select() {
          return query;
        }
      };
    }
  } as const;
}

export const supabase =
  isValidSupabaseUrl(supabaseUrl) && supabaseAnonKey
    ? createClient(supabaseUrl, supabaseAnonKey)
    : createNoopSupabaseClient();
