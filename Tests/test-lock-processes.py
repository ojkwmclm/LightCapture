"""Kernel lock tests against the explicit extended test CLI; no user app is killed."""
import json, os, signal, subprocess, sys, tempfile, pathlib
binary = pathlib.Path(sys.argv[1]).resolve()
with tempfile.TemporaryDirectory(prefix='lightcapture-lock-extended-') as tmp:
    path = str(pathlib.Path(tmp)/'instance.lock')
    owner = subprocess.Popen([str(binary), '--extended-lock-holder', path], stdout=subprocess.PIPE, text=True)
    try:
        assert owner.stdout.readline().strip() == 'HELD'
        competitors = [subprocess.Popen([str(binary), '--instance-lock-probe', path], stdout=subprocess.PIPE) for _ in range(16)]
        codes = [p.wait(timeout=10) for p in competitors]
        assert codes == [3]*16, codes
        os.kill(owner.pid, signal.SIGKILL)
        assert owner.wait(timeout=10) == -signal.SIGKILL
        restart = subprocess.run([str(binary), '--instance-lock-probe', path], timeout=10)
        assert restart.returncode == 0
        print(json.dumps({'status':'PASS','ownerPID':owner.pid,'competitors':16,'competitorExitCodes':codes,'killedOwnerExit':-signal.SIGKILL,'restartExit':restart.returncode,'cases':['AUT-12','INS-01','INS-04','INT-09'],'scope':'actual processes and flock, not normal GUI handoff'}))
    finally:
        if owner.poll() is None: owner.kill(); owner.wait()
