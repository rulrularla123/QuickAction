import AppKit

extension Quick {
    func diagnose(_ state:String){
        guard Date()<diagnosticDeadline else{return}
        FileHandle.standardOutput.write(Data((state+"\n").utf8))
    }
    func permissionHelp(){
        settings()
        error="화면 기록을 허용하면 선택한 영역을 번역할 수 있어요."
        diagnose("permission-help")
    }
    func refreshPermissions(){
        canReadRegion=CGPreflightScreenCaptureAccess()
    }

    func requestRegionPermission(){
        hide()
        canReadRegion=CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess()
        if !canReadRegion, let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"){
            NSWorkspace.shared.open(url)
        }
    }

    // Only an explicit setup launch requests permissions. No input or image is collected.
    func setupPermissions(){
        let deadline=Date().addingTimeInterval(300)
        var askedForRegion=false
        var previous=""
        func check(){
            refreshPermissions()
            let state="region=\(canReadRegion)"
            if previous != state {
                previous=state
                FileHandle.standardOutput.write(Data((state+"\n").utf8))
            }
            guard !canReadRegion,Date()<deadline else{return}
            if !askedForRegion{
                askedForRegion=true
                requestRegionPermission()
            }
            DispatchQueue.main.asyncAfter(deadline:.now()+2){check()}
        }
        check()
    }
}
