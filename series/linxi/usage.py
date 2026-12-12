"""Read only this turn's usage counters from a specified local Codex rollout.
Do not print messages or persist session text. Image service billing is not inferred.
"""
import argparse,json
from pathlib import Path

def diff(log):
    marker='这师傅和主角身高比例差太多'
    with log.open('rb') as f:
        f.seek(0,2); remaining=f.tell(); limit=max(0,remaining-192*2**20); tail=b''; latest=None
        while remaining>limit:
            n=min(2**20,remaining); remaining-=n;f.seek(remaining)
            parts=(f.read(n)+tail).split(b'\n')
            tail=parts.pop(0) if remaining else b''
            for line in reversed(parts):
                if latest is None and b'"type":"token_usage_record"' in line[:150]:
                    latest=json.loads(line)
                if b'"type":"response_item"' in line[:150] and b'"role":"user"' in line[:430] and marker.encode() in line: seen=json.loads(line)['timestamp']
                if b'"type":"turn_context"' in line[:150] and 'seen' in locals() and latest:
                    assert json.loads(line)['payload']['turn_id']==latest['payload']['turn_id']
                    return dict(request_utc=seen,through_utc=latest['timestamp'],usage=latest['payload']['turn_token_usage'],scope='本轮最新 turn_token_usage，不取整个聊天累计。缓存输入包含在总输入内；推理包含在输出内。采样之后的回复及图像服务独立计费未计。')
    raise RuntimeError('No request boundary found')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('log',type=Path);p.add_argument('output',type=Path);a=p.parse_args()
    report=diff(a.log);a.output.write_text(json.dumps(report,ensure_ascii=False,indent=2),'utf8');print(report)
