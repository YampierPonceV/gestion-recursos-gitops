"""Permisos para el rol de ejecución del PostgreSQL del laboratorio."""

import os

from sqlalchemy import create_engine


def main() -> None:
    engine = create_engine(os.environ["DATABASE_URL"])
    with engine.begin() as conn:
        conn.exec_driver_sql("GRANT SELECT ON public.alembic_version TO inventory_api")
        conn.exec_driver_sql("GRANT SELECT, INSERT ON public.audit_logs TO inventory_api")
        conn.exec_driver_sql(
            "GRANT SELECT, INSERT, UPDATE ON public.servers, public.services, public.users, public.sites "
            "TO inventory_api"
        )
        conn.exec_driver_sql("GRANT SELECT, INSERT ON public.token_blocklist TO inventory_api")
        conn.exec_driver_sql(
            "GRANT SELECT, INSERT, DELETE ON public.service_dependencies TO inventory_api"
        )
    engine.dispose()


if __name__ == "__main__":
    main()
