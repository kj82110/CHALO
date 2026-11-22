from typing import Dict, List, Set
from fastapi import WebSocket
import json

class WebSocketManager:
    """Manages active WebSocket connections by user_id and conversation_id."""
    def __init__(self):
        # Maps user_id -> Set of active WebSocket connections
        self.active_user_connections: Dict[int, Set[WebSocket]] = {}
        # Maps conversation_id -> Set of active user_ids currently listening
        self.conversation_listeners: Dict[int, Set[int]] = {}

    async def connect(self, websocket: WebSocket, user_id: int):
        await websocket.accept()
        if user_id not in self.active_user_connections:
            self.active_user_connections[user_id] = set()
        self.active_user_connections[user_id].add(websocket)

    def disconnect(self, websocket: WebSocket, user_id: int):
        if user_id in self.active_user_connections:
            self.active_user_connections[user_id].discard(websocket)
            if not self.active_user_connections[user_id]:
                del self.active_user_connections[user_id]

    def join_conversation(self, conversation_id: int, user_id: int):
        if conversation_id not in self.conversation_listeners:
            self.conversation_listeners[conversation_id] = set()
        self.conversation_listeners[conversation_id].add(user_id)

    def leave_conversation(self, conversation_id: int, user_id: int):
        if conversation_id in self.conversation_listeners:
            self.conversation_listeners[conversation_id].discard(user_id)
            if not self.conversation_listeners[conversation_id]:
                del self.conversation_listeners[conversation_id]

    async def send_personal_message(self, message: dict, user_id: int):
        if user_id in self.active_user_connections:
            disconnected_sockets = set()
            for ws in self.active_user_connections[user_id]:
                try:
                    await ws.send_text(json.dumps(message))
                except Exception:
                    disconnected_sockets.add(ws)
            for dead_ws in disconnected_sockets:
                self.active_user_connections[user_id].discard(dead_ws)

    async def broadcast_to_conversation(self, conversation_id: int, message: dict, exclude_user_id: int = None):
        if conversation_id in self.conversation_listeners:
            for user_id in list(self.conversation_listeners[conversation_id]):
                if user_id != exclude_user_id:
                    await self.send_personal_message(message, user_id)

ws_manager = WebSocketManager()
