import axios from 'axios';

const API_BASE_URL = import.meta.env.VITE_SIEMSOAR_API_URL || 'http://localhost:3101';

const siemsoarApi = axios.create({
  baseURL: API_BASE_URL,
  headers: {
    'Content-Type': 'application/json',
  },
});

// WebSocket connection for real-time alerts
export const connectWebSocket = (onMessage: (data: any) => void) => {
  const wsUrl = import.meta.env.VITE_WS_URL || 'ws://localhost:3101/ws';
  const ws = new WebSocket(wsUrl);
  
  ws.onopen = () => {
    console.log('WebSocket connected');
  };
  
  ws.onmessage = (event) => {
    const data = JSON.parse(event.data);
    onMessage(data);
  };
  
  ws.onerror = (error) => {
    console.error('WebSocket error:', error);
  };
  
  ws.onclose = () => {
    console.log('WebSocket disconnected');
    // Attempt to reconnect after 5 seconds
    setTimeout(() => connectWebSocket(onMessage), 5000);
  };
  
  return ws;
};

export default siemsoarApi;
