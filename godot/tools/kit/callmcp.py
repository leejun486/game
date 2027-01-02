"""Aseprite MCP 서버에 도구 부름을 차례로 보낸다. 실행: 가상환경/bin/python callmcp.py aseprite실행파일 작업폴더 부름.json"""
import asyncio, json, os, sys
from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client
async def main():
    exe, work, calls = sys.argv[1], os.path.abspath(sys.argv[2]), json.load(open(sys.argv[3])); bad = 0
    p = StdioServerParameters(command=sys.executable, args=['-m', 'aseprite_mcp'], env={**os.environ, 'ASEPRITE_PATH': exe, 'ASEPRITE_MCP_WORKSPACE': work}, cwd=work)
    async with stdio_client(p) as (r, w), ClientSession(r, w) as s:
        await s.initialize()
        for name, args in calls:
            q = await s.call_tool(name, args); fail = getattr(q, 'is_error', getattr(q, 'isError', False)); bad += fail; print(name, '오류' if fail else 'ok', ' '.join(getattr(k, 'text', '') for k in q.content)[:600])
    print('오류', bad); sys.exit(bool(bad))
asyncio.run(main())
