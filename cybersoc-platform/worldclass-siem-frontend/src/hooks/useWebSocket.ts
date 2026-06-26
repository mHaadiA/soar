import { useEffect, useRef, useState } from 'react';
import toast from 'react-hot-toast';

export const useWebSocket = (url: string) => {
  const [lastMessage, setLastMessage] = useState<any>(null);
  const [isConnected, setIsConnected] = useState(false);
  const wsRef = useRef<WebSocket | null>(null);

  useEffect(() => {
    const connect = () => {
      try {
        const ws = new WebSocket(url);
        
        ws.onopen = () => {
          console.log('WebSocket connected');
          setIsConnected(true);
          toast.success('Real-time alerts connected');
        };
        
        ws.onmessage = (event) => {
          const data = JSON.parse(event.data);
          setLastMessage(data);
          
          if (data.rule?.level >= 12) {
            toast.error(`🚨 CRITICAL: ${data.rule.description}`, {
              duration: 10000,
              position: 'top-right',
            });
          } else if (data.rule?.level >= 8) {
            toast.warning(`⚠️ HIGH: ${data.rule.description}`, {
              duration: 7000,
              position: 'top-right',
            });
          }
        };
        
        ws.onerror = (error) => {
          console.error('WebSocket error:', error);
          setIsConnected(false);
        };
        
        ws.onclose = () => {
          console.log('WebSocket disconnected, reconnecting in 5 seconds...');
          setIsConnected(false);
          setTimeout(connect, 5000);
        };
        
        wsRef.current = ws;
      } catch (error) {
        console.error('WebSocket connection failed:', error);
        setTimeout(connect, 5000);
      }
    };
    
    connect();
    return () => {
      if (wsRef.current) {
        wsRef.current.close();
      }
    };
  }, [url]);
  
  return { lastMessage, isConnected };
};
