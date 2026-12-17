"""Authorize this app using your local Telethon session or Telegram Desktop tdata."""
import asyncio
from contextlib import closing
import base64
import getpass
import logging
import re
import sqlite3
from pathlib import Path
from urllib.parse import urlparse, parse_qs

def login_token(link):
    parsed = urlparse(link.strip())
    values = parse_qs(parsed.query)
    if parsed.scheme != "tg" or parsed.netloc != "login" or parsed.path not in ("", "/"):
        raise ValueError("Ожидается ссылка tg://login?token=...")
    tokens = values.get("token", [])
    if len(tokens) != 1 or not re.fullmatch(r"[A-Za-z0-9_-]+", tokens[0]):
        raise ValueError("Некорректный токен входа")
    token = tokens[0]
    decoded = base64.urlsafe_b64decode(token + "=" * (-len(token) % 4))
    if not 16 <= len(decoded) <= 1024:
        raise ValueError("Некорректная длина токена")
    return decoded

def read_session(path):
    path = Path(path).expanduser().resolve(strict=True)
    if path.suffix.lower() != ".session" or not path.is_file():
        raise ValueError("Выбери файл Telethon .session")
    with closing(sqlite3.connect(path.as_uri() + "?mode=ro", uri=True)) as connection:
        connection.execute("PRAGMA query_only = ON")
        rows = connection.execute("SELECT dc_id, server_address, port, auth_key FROM sessions").fetchall()
    if len(rows) != 1:
        raise ValueError("В сессии должен быть один дата-центр")
    dc, address, port, key = rows[0]
    if not isinstance(key, bytes) or len(key) != 256:
        raise ValueError("Сессия не содержит действующий ключ авторизации")
    if not isinstance(dc, int) or not isinstance(address, str) or not isinstance(port, int):
        raise ValueError("Повреждённая сессия")
    return dc, address, port, key

async def main():
    from telethon import TelegramClient, functions
    from telethon.sessions import MemorySession
    from telethon.crypto import AuthKey
    print("Telegram Tools: вход на iPhone через локальную сессию.")
    print("Закрой программу, использующую этот .session / tdata.")
    mode = input("1 — Telethon .session; 2 — Telegram Desktop tdata: ").strip()
    path = input("Путь к файлу или папке: ").strip().strip('"')
    if mode == "1":
        dc, address, port, key = read_session(path)
        api_id = int(input("API ID исходной сессии: "))
        api_hash = getpass.getpass("API Hash исходной сессии: ").strip()
        session = MemorySession()
        session.set_dc(dc, address, port)
        session.auth_key = AuthKey(key)
        client = TelegramClient(session, api_id, api_hash, receive_updates=False)
    elif mode == "2":
        from opentele.td import TDesktop
        from opentele.api import API, UseCurrentSession
        source = Path(path).expanduser().resolve(strict=True)
        if not source.is_dir():
            raise ValueError("Укажи папку tdata")
        passcode = getpass.getpass("Локальный пароль Desktop (Enter, если нет): ")
        desktop = TDesktop(str(source), api=API.TelegramDesktop, passcode=passcode or None)
        if not desktop.isLoaded():
            raise ValueError("Не удалось прочитать tdata")
        # Use the source Desktop API profile; never copy keys to the iPhone or a server.
        client = await desktop.ToTelethon(session=MemorySession(), flag=UseCurrentSession, api=API.TelegramDesktop)
    else:
        raise ValueError("Выбери 1 или 2")
    try:
        await client.connect()
        if not await client.is_user_authorized():
            raise ValueError("Сессия отозвана или не авторизована")
        me = await client.get_me()
        print(f"Выбран аккаунт: {me.first_name or ''}, ID {me.id}")
        print("Для tdata используется основной аккаунт Desktop.")
        print("На iPhone открой Данные → Войти через .session / tdata на ПК.")
        print("Вставляй только ссылку, которую только что показал твой Telegram Tools.")
        token = login_token(getpass.getpass("Ссылка входа: "))
        if input("Разрешить вход в своё приложение на iPhone? Напиши ДА: ").strip() != "ДА":
            print("Отменено.")
            return
        await client(functions.auth.AcceptLoginTokenRequest(token=token))
        print("Вход подтверждён. Проверь iPhone; Telegram может запросить пароль 2FA.")
    finally:
        await client.disconnect()

if __name__ == "__main__":
    logging.disable(logging.CRITICAL)
    try:
        asyncio.run(main())
    except (KeyboardInterrupt, EOFError):
        print("\nОтменено.")
    except Exception as error:
        # Do not print session paths, auth keys, login tokens or library request dumps.
        if isinstance(error, ValueError):
            print(str(error))
        else:
            print(f"Не удалось выполнить вход ({type(error).__name__}). Проверь сессию и зависимости. Если ссылка устарела, создай новую на iPhone.")
