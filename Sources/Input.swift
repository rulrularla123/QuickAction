import AppKit
import Carbon.HIToolbox

enum Trigger:String,CaseIterable {
    case optionZ="⌥Z",optionQ="⌥Q",f6="F6",controlSpace="⌃Space",optionSpace="⌥Space",off="사용 안 함"
    var binding:(Int,Int)? {
        switch self {
        case .optionZ:return (kVK_ANSI_Z,optionKey)
        case .optionQ:return (kVK_ANSI_Q,optionKey)
        case .f6:return (kVK_F6,0)
        case .controlSpace:return (kVK_Space,controlKey)
        case .optionSpace:return (kVK_Space,optionKey)
        case .off:return nil
        }
    }
}

extension Quick {
    func setupKeys(){
        // Handle the press immediately. A release only re-arms the registered shortcut.
        var specs=[kEventHotKeyPressed,kEventHotKeyReleased].map {
            EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32($0))
        }
        let context=Unmanaged.passUnretained(self).toOpaque()
        let status=InstallEventHandler(GetApplicationEventTarget(),{_,event,ptr in
            guard let event,let ptr else{return OSStatus(eventNotHandledErr)}
            var id=EventHotKeyID()
            guard GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&id)==noErr,id.signature==0x51414354 else{return OSStatus(eventNotHandledErr)}
            let q=Unmanaged<Quick>.fromOpaque(ptr).takeUnretainedValue()
            let pressed=GetEventKind(event)==UInt32(kEventHotKeyPressed)
            let timestamp=GetEventTime(event)
            Task { @MainActor in
                if !pressed {q.lastTrigger=nil;return}
                let last=q.lastTrigger
                q.lastTrigger=timestamp
                if let last,timestamp-last < 0.8 {return}
                q.diagnose("shortcut-pressed")
                q.capture()
            }
            return noErr
        },2,&specs,context,nil)
        if status==noErr {registerShortcut()} else {shortcutIssue="단축키 준비 실패 · 메뉴에서 바로 번역을 선택하세요."}
    }
    var actionName:String {hotkey==nil ? "영역 번역":"영역 번역  "+trigger.rawValue}
    func registerShortcut(){changeShortcut(trigger)}
    func changeShortcut(_ next:Trigger){
        if next==trigger,hotkey != nil {shortcutIssue="";return}
        var newKey:EventHotKeyRef?
        if let (vk,mod)=next.binding {
            let id=EventHotKeyID(signature:0x51414354,id:UInt32(1+(Trigger.allCases.firstIndex(of:next) ?? 0)))
            let code=RegisterEventHotKey(UInt32(vk),UInt32(mod),id,GetApplicationEventTarget(),0,&newKey)
            guard code==noErr,newKey != nil else {
                shortcutIssue=next.rawValue+" 등록 실패 · 다른 조합을 고르세요."
                return
            }
        }
        if let old=hotkey,UnregisterEventHotKey(old) != noErr{
            if let newKey{UnregisterEventHotKey(newKey)}
            shortcutIssue="기존 단축키를 해제하지 못했어요."
            return
        }
        hotkey=newKey
        trigger=next
        UserDefaults.standard.set(next.rawValue,forKey:"translationTrigger")
        shortcutIssue=""
        tray.button?.toolTip="QuickAction · "+actionName
    }
    @objc func fromSelection(_ board:NSPasteboard,userData:String?,error:AutoreleasingUnsafeMutablePointer<NSString?>){
        if let value=board.string(forType:.string){load(value,immediate:true,at:NSEvent.mouseLocation)}
    }
    @objc func paste(){
        let board=NSPasteboard.general
        if let s=board.string(forType:.string),!s.isEmpty{load(s,immediate:true,at:NSEvent.mouseLocation)}
        else if let d=board.data(forType:.png) ?? board.data(forType:.tiff){recognize(d)}
        else {home();error="클립보드에 글자나 이미지가 없어요."}
    }
    @objc func capture(){
        guard !capturing,panel.attachedSheet==nil else{return}
        if busy && cloudTask != nil {panel.orderFrontRegardless();return}
        refreshPermissions()
        guard canReadRegion else{permissionHelp();return}
        let origin=NSWorkspace.shared.frontmostApplication?.bundleIdentifier?.lowercased() ?? ""
        let discord=["com.hnc.discord","com.hnc.discordptb","com.hnc.discordcanary"].contains(origin)
        capturing=true
        diagnose("region-picker")
        hide()
        let ticket=job
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        let image=folder.appendingPathComponent("region.png")
        let p=Process()
        p.executableURL=URL(fileURLWithPath:"/usr/sbin/screencapture")
        p.arguments=["-i","-s","-x","-t","png",image.path]
        p.terminationHandler={proc in
            defer{try? FileManager.default.removeItem(at:folder)}
            let data=proc.terminationStatus==0 ? try? Data(contentsOf:image):nil
            DispatchQueue.main.async{
                self.capturing=false
                guard ticket==self.job else{return}
                guard let data else{self.diagnose("region-cancelled");return}
                self.diagnose("region-received")
                // Let the system selection overlay finish returning focus.
                let point=NSEvent.mouseLocation
                DispatchQueue.main.asyncAfter(deadline:.now()+0.16){
                    guard ticket==self.job else{return}
                    self.recognize(data,at:point,region:true,discord:discord)
                }
            }
        }
        do{
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
            try p.run()
        }catch{capturing=false;try? FileManager.default.removeItem(at:folder);regionFailure("영역 캡처를 시작하지 못했어요.")}
    }
    func regionFailure(_ message:String){
        busy=false
        regionSession=true
        show(.scan,at:anchor)
        error=message
        diagnose("region-failed")
        reportVisible("error")
    }
    func recognize(_ data:Data,at point:CGPoint=NSEvent.mouseLocation,region:Bool=false,discord:Bool=false){
        text="";context="";lastAnswer=nil;result="";explanation=""
        regionSession=true
        show(.scan,at:point)
        busy=true
        let token=job
        reportVisible("scan")
        DispatchQueue.main.asyncAfter(deadline:.now()+65){[weak self] in
            guard let self,self.job==token,self.page == .scan,self.busy else{return}
            self.regionFailure("인식이 오래 걸려요. 더 작은 영역을 지정해 주세요.")
        }
        recognitionTask?.cancel()
        recognitionTask=Task {
            let page=await RegionReader.shared.read(data)
            guard !Task.isCancelled,token==job else{return}
            recognitionTask=nil
            busy=false
            guard let value=page?.text,!value.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{
                regionFailure("글자가 보이지 않아요. 글자 주위에 여백을 조금 남겨 선택해 주세요.");return
            }
            guard value.utf8.count<=120000 else{regionFailure("글자가 너무 많아요. 일부만 선택해 주세요.");return}
            diagnose("ocr-read")
            load(value,immediate:true,at:point,region:region,discord:discord,layout:page)
        }
    }
}
