from backend.app.core.database import engine, Base
import backend.app.models

def init_db():
    print("Creating all tables in SQLite database...")
    Base.metadata.create_all(bind=engine)
    print("Database tables created successfully!")

if __name__ == "__main__":
    init_db()
