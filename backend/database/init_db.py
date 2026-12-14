
from database.db import Base, engine
from database import models

def create_tables():
    Base.metadata.create_all(bind=engine)
    print("All database tables created successfully!")

if __name__ == "__main__":
    create_tables()
