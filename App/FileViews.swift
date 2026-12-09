import SwiftUI
import TuttofareCore
import PhotosUI
import UniformTypeIdentifiers
import ImageIO
import QuickLook

struct SelectedFile:Identifiable {
    let id=UUID().uuidString
    let name:String
    let mime:String
    let data:Data
    init(name:String,data:Data) throws {
        guard (1...20_971_520).contains(data.count) else {throw APIError.validation("Scegli un file fino a 20 MB.")}
        let mime:String
        if data.prefix(5)==Data("%PDF-".utf8) {mime="application/pdf"}
        else if let source=CGImageSourceCreateWithData(data as CFData,nil),CGImageSourceGetCount(source)>0,let type=CGImageSourceGetType(source),let found=UTType(type as String)?.preferredMIMEType,["image/jpeg","image/png","image/heic","image/heif"].contains(found) {mime=found}
        else {throw APIError.validation("Scegli un PDF o una foto JPEG, PNG o HEIC valida.")}
        self.name=name;self.data=data;self.mime=mime
    }
}

struct FileUploadView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let context:AttachmentContext
    let title:String
    var offerExtraction=true
    var completionTask:WorkTask?=nil
    @State private var extractSource:String?
    @State private var extracting=false
    @State private var selected:[SelectedFile]=[]
    @State private var photos:[PhotosPickerItem]=[]
    @State private var importer=false
    @State private var camera=false
    @State private var category="photo"
    @State private var phase="survey"
    @State private var busy=false
    @State private var problem:String?
    @State private var progress=""
    init(practice:Practice,task:WorkTask?=nil){context=AttachmentContext(practice:practice.id,task:task?.id);title=task?.title ?? practice.client;completionTask=task;_category=State(initialValue:["quote_file","signed_quote"].contains(task?.workflow_key ?? "") ? "quote":task?.workflow_key=="conformity" ? "reference":"photo");_phase=State(initialValue:PracticeGuide.needsSurvey(practice) ? "survey":"work");offerExtraction=task?.workflow_key != "signed_quote"}
    init(context:AttachmentContext,title:String,initialCategory:String="photo",offerExtraction:Bool=true){self.context=context;self.title=title;self.offerExtraction=offerExtraction;_category=State(initialValue:initialCategory)}
    var body:some View {
        NavigationStack {
            form.brandedNavigation().navigationTitle("Foto e documenti")
                .safeAreaInset(edge:.bottom,spacing:0) {
                    if !selected.isEmpty {ActionFooter(title:"Salva \(selected.count) allegati",busy:busy,hint:busy ? progress:""){Task{await upload()}}}
                }
                .interactiveDismissDisabled(busy)
                .toolbar{ToolbarItem(placement:.cancellationAction){Button("Chiudi"){dismiss()}.disabled(busy)}}
                .fileImporter(isPresented:$importer,allowedContentTypes:[.pdf,.jpeg,.png,.heic],allowsMultipleSelection:true,onCompletion:importFiles)
                .sheet(isPresented:$extracting,onDismiss:{dismiss()}){if let p=store.workspace.practices.first(where:{$0.id==context.practice}),let extractSource {QuoteScopeEditor(practice:p,initialSource:extractSource)}}
                .onChange(of:photos){_,items in guard !items.isEmpty else{return};Task{await importPhotos(items)}}
                #if os(iOS)
                .sheet(isPresented:$camera){CameraCapture(completion:cameraResult)}
                #endif
        }
        #if os(macOS)
        .frame(minWidth:560,minHeight:540)
        #endif
    }
    private var form:some View {
        Form {
            Section{Text(title).font(BrandFont.headline);Text("Foto e PDF rimangono collegati a questo lavoro. Fino a 20 MB per file.").font(BrandFont.subheadline).foregroundStyle(.secondary)}
            if ["quote_file","signed_quote","conformity"].contains(completionTask?.workflow_key ?? "") {Section{Text("Allega il PDF corretto: dopo il caricamento confermerò questo controllo, se tutti i requisiti sono pronti.").font(BrandFont.subheadline)}}
            sourceSection
            if !selected.isEmpty {filesSection;categorySection}
            if let problem{Section{Text(problem).foregroundStyle(Brand.accent)}}
            if busy{ProgressView(progress)}
        }.brandedForm()
    }
    private var sourceSection:some View {
        Section("Aggiungi allegati") {
            #if os(iOS)
            if UIImagePickerController.isSourceTypeAvailable(.camera){Button{camera=true}label:{Label("Scatta una foto",systemImage:"camera")}.disabled(busy)}
            #endif
            PhotosPicker(selection:$photos,maxSelectionCount:10,matching:.images){Label("Scegli le foto",systemImage:"photo.on.rectangle")}.disabled(busy)
            Button{importer=true}label:{Label("Scegli PDF o file",systemImage:"folder")}.disabled(busy)
        }
    }
    private var filesSection:some View {
        Section("File pronti · \(selected.count)") {
            ForEach(selected){file in
                HStack {
                    Label(file.name,systemImage:file.mime=="application/pdf" ? "doc.richtext":"photo").lineLimit(2)
                    Spacer()
                    Button{selected.removeAll{$0.id==file.id}}label:{Image(systemName:"xmark.circle")}.buttonStyle(.borderless).disabled(busy)
                }
            }
        }
    }
    private var categorySection:some View {
        Section("Come archiviarli?") {
            Picker("Tipo",selection:$category) {
                if selected.allSatisfy({$0.mime != "application/pdf"}){Text("Foto").tag("photo")}
                Text("Preventivo").tag("quote");Text("Offerta fornitore").tag("supplier");Text("Altro documento").tag("reference")
                if store.person != .ale{Text("Riservato all’ufficio").tag("office")}
            }
            if category=="photo"{Picker("Momento",selection:$phase){Text("Sopralluogo").tag("survey");Text("Intervento").tag("work");Text("Altro").tag("other")}}
            if category=="office"{Text("Visibile a Mattia e Fabi.").font(BrandFont.caption)}
        }.disabled(busy || ["quote_file","signed_quote","conformity"].contains(completionTask?.workflow_key ?? ""))
    }
    private func importFiles(_ result:Result<[URL],Error>) {
        do {
            for url in try result.get() {
                let scoped=url.startAccessingSecurityScopedResource();defer{if scoped{url.stopAccessingSecurityScopedResource()}}
                let size=try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
                guard (1...20_971_520).contains(size)else{throw APIError.validation("Scegli file fino a 20 MB.")}
                try append(name:url.lastPathComponent,data:Data(contentsOf:url))
            }
        }catch{problem=error.localizedDescription}
    }
    private func importPhotos(_ items:[PhotosPickerItem])async {
        busy=true;progress="Preparazione foto…";defer{busy=false;photos=[]}
        do {
            for item in items {
                guard let data=try await item.loadTransferable(type:Data.self)else{throw APIError.validation("Foto non disponibile.")}
                let ext=item.supportedContentTypes.first?.preferredFilenameExtension ?? "jpg"
                try append(name:"Foto-"+String(UUID().uuidString.prefix(8))+"."+ext,data:data)
            }
        }catch{problem=error.localizedDescription}
    }
    #if os(iOS)
    private func cameraResult(_ data:Data?) {
        camera=false;guard let data else{return}
        do{try append(name:"Foto-"+String(UUID().uuidString.prefix(8))+".jpg",data:data)}catch{problem=error.localizedDescription}
    }
    #endif

    private func append(name:String,data:Data)throws{selected.append(try SelectedFile(name:name,data:data));if selected.contains(where:{$0.mime=="application/pdf"}) && category=="photo"{category="reference"};problem=nil}
    private func upload() async {
        busy=true;defer{busy=false}
        let files=selected
        if ["quote_file","signed_quote","conformity"].contains(completionTask?.workflow_key ?? ""), files.contains(where:{$0.mime != "application/pdf"}) {problem="Per questo controllo scegli un PDF.";return}
        for (index,file) in files.enumerated() {
            progress="Salvataggio \(index+1) di \(files.count)…"
            if await store.uploadFile(file,context:context,category:category,phase:category=="photo" ? phase:"other") { selected.removeAll{$0.id==file.id} }
            else {problem=store.error;store.error=nil;return}
        }
        await store.refresh()
        if let task=completionTask,["quote_file","signed_quote","conformity"].contains(task.workflow_key ?? ""), let fresh=store.workspace.tasks.first(where:{$0.id==task.id}) {
            await store.completeQuickTask(fresh)
        }
        if category=="quote",offerExtraction,store.person != .ale,let file=files.last(where:{$0.mime=="application/pdf"}),store.workspace.documents.contains(where:{$0.id==file.id}) {
            extractSource=file.id;extracting=true
        } else {dismiss()}
    }

}
#if os(iOS)
struct CameraCapture:UIViewControllerRepresentable {
    let completion:(Data?)->Void
    func makeCoordinator()->Coordinator{Coordinator(completion)}
    func makeUIViewController(context:Context)->UIImagePickerController{let picker=UIImagePickerController();picker.sourceType = .camera;picker.delegate=context.coordinator;return picker}
    func updateUIViewController(_ uiViewController:UIImagePickerController,context:Context){}
    final class Coordinator:NSObject,UIImagePickerControllerDelegate,UINavigationControllerDelegate {
        let completion:(Data?)->Void
        init(_ completion:@escaping(Data?)->Void){self.completion=completion}
        func imagePickerControllerDidCancel(_ picker:UIImagePickerController){completion(nil)}
        func imagePickerController(_ picker:UIImagePickerController,didFinishPickingMediaWithInfo info:[UIImagePickerController.InfoKey:Any]){completion((info[.originalImage] as? UIImage)?.jpegData(compressionQuality:0.9))}
    }
}
#endif

struct PracticeFiles:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    var task:WorkTask?=nil
    @State private var uploading=false
    @State private var previewURL:URL?
    @State private var temporaryFolder:URL?
    @State private var opening:String?
    private var documents:[Document] {store.workspace.documents.filter{$0.practice==practice.id && (task==nil || $0.task==task?.id)}}
    private var photos:[Photo] {store.workspace.photos.filter{$0.practice==practice.id && (task==nil || $0.task==task?.id)}}
    var body:some View {
        Panel {
            VStack(alignment:.leading,spacing:16) {
                HStack(alignment:.top) {
                    SectionHeading(title:task==nil ? "Foto e documenti":"Allegati dell’incarico",subtitle:task==nil ? "Sopralluogo, preventivo e offerte nello stesso posto.":"")
                    Spacer(minLength:5)
                    if store.isCloud && !["closed","rejected"].contains(practice.status) && (task==nil || store.person != .ale || task?.assignee=="Ale") {
                        Button {uploading=true} label:{Image(systemName:"plus").frame(minWidth:32,minHeight:32)}.buttonStyle(SecondaryActionStyle()).accessibilityLabel("Aggiungi foto o documento")
                    }
                }
                if photos.isEmpty && documents.isEmpty {Text("Nessun allegato in questa sezione.").font(BrandFont.subheadline).foregroundStyle(.secondary)}
                if !photos.isEmpty {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:110,maximum:170))],spacing:12) {
                        ForEach(photos) {file in Button{open(file.id)}label:{
                            VStack(alignment:.leading,spacing:6){FileThumbnail(id:file.id).frame(height:125).clipped().clipShape(RoundedRectangle(cornerRadius:BrandRadius.control));Text(file.phase=="survey" ? "Sopralluogo":"Intervento").font(BrandFont.caption2).foregroundStyle(.secondary);Text(file.filename).font(BrandFont.caption).lineLimit(1)}
                        }.buttonStyle(.plain).disabled(opening != nil)}
                    }
                }
                ForEach(documents) {file in
                    Button {open(file.id)}label:{
                        HStack(spacing:14){FileThumbnail(id:file.id).frame(width:66,height:86).clipShape(RoundedRectangle(cornerRadius:BrandRadius.control)).overlay(RoundedRectangle(cornerRadius:BrandRadius.control).stroke(Brand.line));VStack(alignment:.leading,spacing:5){Text(file.filename).font(BrandFont.subheadline.weight(.semibold)).lineLimit(3);Text(categoryLabel(file.category)+" · "+Person.label(file.author)).font(BrandFont.caption).foregroundStyle(.secondary)};Spacer(minLength:0);Image(systemName:"arrow.up.right.square").foregroundStyle(.secondary)}.padding(12).background(Brand.background,in:RoundedRectangle(cornerRadius:16))
                    }.buttonStyle(.plain).disabled(opening != nil)
                }
                if opening != nil {ProgressView("Apertura del file…")}
            }
        }.sheet(isPresented:$uploading){FileUploadView(practice:practice,task:task)}
            .quickLookPreview($previewURL)
            .onChange(of:previewURL){_,url in if url==nil {cleanup()} }
            .onDisappear{cleanup()}
    }
    private func categoryLabel(_ category:String)->String {["quote":"Preventivo","supplier":"Offerta fornitore","office":"Riservato all’ufficio","reference":"Documento"][category] ?? "Documento"}
    private func open(_ id:String) {
        opening=id
        Task {defer{opening=nil};do{
            let (data,_,mime)=try await store.downloadFile(id)
            cleanup()
            let folder=FileManager.default.temporaryDirectory.appendingPathComponent("Tuttofare-preview-"+UUID().uuidString,isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            temporaryFolder=folder
            let ext=UTType(mimeType:mime)?.preferredFilenameExtension ?? "bin"
            let url=folder.appendingPathComponent("Allegato."+ext)
            #if os(iOS)
            try data.write(to:url,options:[.atomic,.completeFileProtection])
            #else
            try data.write(to:url,options:.atomic)
            try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:url.path)
            #endif
            previewURL=url
        }catch{cleanup();store.error=error.localizedDescription}}
    }
    private func cleanup(){if let temporaryFolder {try? FileManager.default.removeItem(at:temporaryFolder)};temporaryFolder=nil}
}
struct FileThumbnail:View {
    @EnvironmentObject private var store:WorkspaceStore
    let id:String
    @State private var image:CGImage?
    @State private var failed=false
    private var permitted:Bool {store.workspace.documents.contains{$0.id==id} || store.workspace.photos.contains{$0.id==id}}
    private var pdf:Bool {store.workspace.documents.first{$0.id==id}?.mime=="application/pdf"}
    var body:some View {
        Group {
            if permitted,let image {Image(decorative:image,scale:1).resizable().scaledToFit().frame(maxWidth:.infinity,maxHeight:.infinity).background(.white)}
            else {VStack(spacing:8){Image(systemName:pdf ? "doc.richtext":"photo").font(BrandFont.title2);if failed{Text("Apri il file").font(BrandFont.caption2)}else if permitted{ProgressView().controlSize(.small)}}.foregroundStyle(.secondary).frame(maxWidth:.infinity,maxHeight:.infinity).background(Brand.background)}
        }.accessibilityHidden(true).task(id:store.workspace.actor.userId+id+String(permitted)){
            image=nil;failed=false;guard permitted else{return}
            do{let(data,_,mime)=try await store.downloadFile(id);guard !Task.isCancelled else{return};image=AttachmentPreview.make(data,mime:mime);failed=image==nil}catch{failed=true}
        }
    }
}
enum AttachmentPreview {
    static func make(_ data:Data,mime:String)->CGImage? {
        if mime=="application/pdf" {
            guard let provider=CGDataProvider(data:data as CFData),let document=CGPDFDocument(provider),let page=document.page(at:1) else{return nil}
            let box=page.getBoxRect(.cropBox);guard box.width>0,box.height>0 else{return nil}
            let scale=min(400/box.width,500/box.height),width=max(1,Int(box.width*scale)),height=max(1,Int(box.height*scale))
            guard let c=CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)else{return nil}
            c.setFillColor(CGColor(gray:1,alpha:1));c.fill(CGRect(x:0,y:0,width:width,height:height));c.concatenate(page.getDrawingTransform(.cropBox,rect:CGRect(x:0,y:0,width:width,height:height),rotate:0,preserveAspectRatio:true));c.drawPDFPage(page);return c.makeImage()
        }
        guard let source=CGImageSourceCreateWithData(data as CFData,nil)else{return nil}
        return CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:500,kCGImageSourceCreateThumbnailWithTransform:true] as CFDictionary)
    }
}

struct LinkedFiles:View {
    @EnvironmentObject private var store:WorkspaceStore
    let context:AttachmentContext
    let title:String
    var editable=true
    @State private var uploading=false
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            if editable{Button{uploading=true}label:{Label("Foto e allegati",systemImage:"paperclip")}.font(BrandFont.subheadline).buttonStyle(SecondaryActionStyle())}
            ForEach(store.workspace.documents.filter{matches(reminder:$0.reminder,extra:$0.extra,observation:$0.observation,message:$0.message)}){FileRow(id:$0.id,name:$0.filename)}
            ForEach(store.workspace.photos.filter{matches(reminder:$0.reminder,extra:$0.extra,observation:$0.observation,message:$0.message)}){FileRow(id:$0.id,name:$0.filename)}
        }.sheet(isPresented:$uploading){FileUploadView(context:context,title:title)}
    }
    private func matches(reminder:String?,extra:String?,observation:String?,message:String?)->Bool{if let m=context.message{return m==message};if let r=context.reminder{return r==reminder};if let e=context.extra{return e==extra};if let o=context.observation{return o==observation};return false}
}
struct ReminderFiles:View {let reminder:Reminder;var body:some View{LinkedFiles(context:AttachmentContext(practice:reminder.practice,reminder:reminder.id),title:reminder.title,editable:reminder.status=="open")}}
struct ObservationPhotoButton:View{let practice:Practice;let observation:String;var editable=true;var body:some View{LinkedFiles(context:AttachmentContext(practice:practice.id,observation:observation),title:practice.client,editable:editable)}}
struct ExtraPhotoButton:View{let practice:Practice;let extra:String;var editable=true;var body:some View{LinkedFiles(context:AttachmentContext(practice:practice.id,extra:extra),title:practice.client,editable:editable)}}
struct FileRow:View {
    @EnvironmentObject private var store:WorkspaceStore
    let id:String
    let name:String
    @State private var url:URL?
    @State private var folder:URL?
    @State private var busy=false
    var body:some View{Button{Task{busy=true;defer{busy=false};do{let(data,_,mime)=try await store.downloadFile(id);let f=FileManager.default.temporaryDirectory.appendingPathComponent("Tuttofare-"+UUID().uuidString);try FileManager.default.createDirectory(at:f,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700]);folder=f;let u=f.appendingPathComponent("Allegato."+(UTType(mimeType:mime)?.preferredFilenameExtension ?? "bin"));try data.write(to:u,options:.atomic);try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:u.path)
#if os(iOS)
try FileManager.default.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:u.path)
#endif
url=u}catch{store.error=error.localizedDescription}}}label:{HStack(spacing:12){FileThumbnail(id:id).frame(width:52,height:64).clipShape(RoundedRectangle(cornerRadius:BrandRadius.control));VStack(alignment:.leading,spacing:5){Text(busy ? "Apertura…":name).font(BrandFont.subheadline.weight(.medium)).lineLimit(3);Text("Tocca per aprire").font(BrandFont.caption).foregroundStyle(.secondary)};Spacer(minLength:0);Image(systemName:"arrow.up.right.square").font(BrandFont.caption).foregroundStyle(.secondary)}}.buttonStyle(.plain).disabled(busy).quickLookPreview($url).onChange(of:url){_,v in if v==nil{cleanup()}}.onDisappear{cleanup()}}
    private func cleanup(){if let folder{try? FileManager.default.removeItem(at:folder)};folder=nil}
}
