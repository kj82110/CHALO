"""Upgrade chat, FCM device tokens, notifications, and demo ride flag

Revision ID: 9f8e7d6c5b4a
Revises: 4d013b6f73b1
Create Date: 2026-12-24 00:30:00.000000

"""
from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa

revision: str = "9f8e7d6c5b4a"
down_revision: Union[str, Sequence[str], None] = "4d013b6f73b1"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _has_table(name: str) -> bool:
    bind = op.get_bind()
    return sa.inspect(bind).has_table(name)


def _has_column(table: str, col: str) -> bool:
    bind = op.get_bind()
    cols = [c["name"] for c in sa.inspect(bind).get_columns(table)]
    return col in cols


def upgrade() -> None:
    if _has_table("conversations") and not _has_column("conversations", "direct_key"):
        op.add_column("conversations", sa.Column("direct_key", sa.String(length=120), nullable=True))
        op.create_index("ix_conversations_direct_key", "conversations", ["direct_key"], unique=True)

    if _has_table("messages"):
        if not _has_column("messages", "client_msg_id"):
            op.add_column("messages", sa.Column("client_msg_id", sa.String(length=64), nullable=True))
            op.create_index("ix_messages_client_msg_id", "messages", ["client_msg_id"], unique=False)
        if not _has_column("messages", "status"):
            op.add_column("messages", sa.Column("status", sa.String(length=20), nullable=False, server_default="sent"))
        if not _has_column("messages", "delivered_at"):
            op.add_column("messages", sa.Column("delivered_at", sa.DateTime(), nullable=True))
        if not _has_column("messages", "read_at"):
            op.add_column("messages", sa.Column("read_at", sa.DateTime(), nullable=True))

    if _has_table("notifications"):
        if not _has_column("notifications", "sender_id"):
            op.add_column("notifications", sa.Column("sender_id", sa.Integer(), nullable=True))
        if not _has_column("notifications", "sender_name"):
            op.add_column("notifications", sa.Column("sender_name", sa.String(length=100), nullable=True))
        if not _has_column("notifications", "conversation_id"):
            op.add_column("notifications", sa.Column("conversation_id", sa.Integer(), nullable=True))
        if not _has_column("notifications", "ride_id"):
            op.add_column("notifications", sa.Column("ride_id", sa.Integer(), nullable=True))
        if not _has_column("notifications", "dedupe_key"):
            op.add_column("notifications", sa.Column("dedupe_key", sa.String(length=120), nullable=True))
            op.create_index("ix_notifications_dedupe_key", "notifications", ["dedupe_key"], unique=False)

    if _has_table("rides") and not _has_column("rides", "is_demo"):
        op.add_column("rides", sa.Column("is_demo", sa.Boolean(), nullable=False, server_default=sa.text("0")))

    if not _has_table("device_tokens"):
        op.create_table(
            "device_tokens",
            sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
            sa.Column("token", sa.String(length=512), nullable=False),
            sa.Column("platform", sa.String(length=20), nullable=False, server_default="android"),
            sa.Column("device_name", sa.String(length=100), nullable=True),
            sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.text("1")),
            sa.Column("last_seen_at", sa.DateTime(), nullable=False),
            sa.Column("created_at", sa.DateTime(), nullable=False),
            sa.Column("updated_at", sa.DateTime(), nullable=False),
        )
        op.create_index("ix_device_tokens_user_id", "device_tokens", ["user_id"], unique=False)
        op.create_index("ix_device_tokens_token", "device_tokens", ["token"], unique=True)


def downgrade() -> None:
    if _has_table("device_tokens"):
        op.drop_table("device_tokens")
    if _has_table("rides") and _has_column("rides", "is_demo"):
        op.drop_column("rides", "is_demo")
    if _has_table("notifications"):
        for col in ("dedupe_key", "ride_id", "conversation_id", "sender_name", "sender_id"):
            if _has_column("notifications", col):
                op.drop_column("notifications", col)
    if _has_table("messages"):
        for col in ("read_at", "delivered_at", "status", "client_msg_id"):
            if _has_column("messages", col):
                op.drop_column("messages", col)
    if _has_table("conversations") and _has_column("conversations", "direct_key"):
        op.drop_column("conversations", "direct_key")
