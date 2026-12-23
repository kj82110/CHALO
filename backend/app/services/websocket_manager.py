from typing import Dict, Optional, Set
from fastapi import WebSocket
import json
import logging

logger = logging.getLogger("chalo.ws")


class WebSocketManager:
    """Manages active WebSocket connections by user_id and conversation_id."""

    def __init__(self):
        # Maps user_id -> Set of active WebSocket connections (user global sockets + chat sockets)
        self.active_user_connections: Dict[int, Set[WebSocket]] = {}
        # Maps conversation_id -> Set of active user_ids currently viewing that conversation
        self.conversation_listeners: Dict[int, Set[int]] = {}
        # Maps websocket -> conversation_id for clean disconnect cleanup
        self._socket_conv_map: Dict[WebSocket, int] = {}

    async def connect(self, websocket: WebSocket, user_id: int, conversation_id: Optional[int] = None):
        await websocket.accept()
        if user_id not in self.active_user_connections:
            self.active_user_connections[user_id] = set()
        self.active_user_connections[user_id].add(websocket)
        if conversation_id is not None:
            self.join_conversation(conversation_id, user_id)
            self._socket_conv_map[websocket] = conversation_id

    def disconnect(self, websocket: WebSocket, user_id: int):
        conv_id = self._socket_conv_map.pop(websocket, None)
        if user_id in self.active_user_connections:
            self.active_user_connections[user_id].discard(websocket)
            if not self.active_user_connections[user_id]:
                del self.active_user_connections[user_id]
        if conv_id is not None:
            # Leave conversation only if user has no remaining sockets bound to that conversation
            still_in_conv = any(
                self._socket_conv_map.get(ws) == conv_id
                for ws in self.active_user_connections.get(user_id, set())
            )
            if not still_in_conv:
                self.leave_conversation(conv_id, user_id)

    def join_conversation(self, conversation_id: int, user_id: int):
        if conversation_id not in self.conversation_listeners:
            self.conversation_listeners[conversation_id] = set()
        self.conversation_listeners[conversation_id].add(user_id)

    def leave_conversation(self, conversation_id: int, user_id: int):
        if conversation_id in self.conversation_listeners:
            self.conversation_listeners[conversation_id].discard(user_id)
            if not self.conversation_listeners[conversation_id]:
                del self.conversation_listeners[conversation_id]

    def is_user_online(self, user_id: int) -> bool:
        return bool(self.active_user_connections.get(user_id))

    def is_user_in_conversation(self, conversation_id: int, user_id: int) -> bool:
        return user_id in self.conversation_listeners.get(conversation_id, set())

    async def send_personal_message(self, message: dict, user_id: int):
        sockets = list(self.active_user_connections.get(user_id, set()))
        if not sockets:
            return
        payload = json.dumps(message)
        disconnected_sockets = []
        for ws in sockets:
            try:
                await ws.send_text(payload)
            except Exception as e:
                logger.debug("WebSocket send failed for user %s: %s", user_id, e)
                disconnected_sockets.append(ws)
        for dead_ws in disconnected_sockets:
            self.disconnect(dead_ws, user_id)

    async def broadcast_to_conversation(
        self, conversation_id: int, message: dict, exclude_user_id: Optional[int] = None
    ):
        listeners = list(self.conversation_listeners.get(conversation_id, set()))
        for user_id in listeners:
            if exclude_user_id is not None and user_id == exclude_user_id:
                continue
            await self.send_personal_message(message, user_id)


ws_manager = WebSocketManager()
