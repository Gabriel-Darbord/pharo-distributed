"
I am the functions of Windows that the library needs. Each of my methods is one function and answers what it answers. Those that name no file are in kernel32. Texts go as UTF-16 with a zero at the end: see DsWindowsSystem>>#wide:.

	DsWindowsLibrary uniqueInstance currentProcessId
"
Class {
	#name : 'DsWindowsLibrary',
	#superclass : 'FFILibrary',
	#category : 'Distributed-System',
	#package : 'Distributed',
	#tag : 'System'
}

{ #category : 'sockets' }
DsWindowsLibrary >> bind: socket to: address size: size [
	"Answer 0 when nobody else has the port."

	^ self ffiCall: #( int bind #( void #* socket #, void #* address #, int size ) ) library: 'ws2_32.dll'
]

{ #category : 'handles' }
DsWindowsLibrary >> closeHandle: handle [

	^ self ffiCall: #( int CloseHandle #( void * handle ) )
]

{ #category : 'sockets' }
DsWindowsLibrary >> closeSocket: socket [

	^ self ffiCall: #( int closesocket #( void #* socket ) ) library: 'ws2_32.dll'
]

{ #category : 'files' }
DsWindowsLibrary >> createFile: path access: access share: share security: security disposition: disposition attributes: attributes [

	^ self ffiCall: #( void * CreateFileW #( void * path , uint32 access , uint32 share , void * security , uint32 disposition , uint32 attributes , NULL ) )
]

{ #category : 'processes' }
DsWindowsLibrary >> createJob: name security: security [

	^ self ffiCall: #( void * CreateJobObjectW #( void * security , void * name ) )
]

{ #category : 'processes' }
DsWindowsLibrary >> createMutex: name [
	"Answer a handle also when there is one of this name. Then the last error is 183."

	^ self ffiCall: #( void * CreateMutexW #( NULL , int 0 , void * name ) )
]

{ #category : 'processes' }
DsWindowsLibrary >> createProcess: commandLine flags: flags startup: startup into: information [
	"The handles that the new process gets are in the startup information, and are the only ones."

	^ self ffiCall: #( int CreateProcessW #( NULL , void * commandLine , NULL , NULL , int 1 , uint32 flags , NULL , NULL , void * startup , void * information ) )
]

{ #category : 'security' }
DsWindowsLibrary >> currentProcess [
	"A handle that need not be closed."

	^ self ffiCall: #( void * GetCurrentProcess #( ) )
]

{ #category : 'processes' }
DsWindowsLibrary >> currentProcessId [

	^ self ffiCall: #( uint32 GetCurrentProcessId #( ) )
]

{ #category : 'processes' }
DsWindowsLibrary >> deleteAttributes: list [

	^ self ffiCall: #( void DeleteProcThreadAttributeList #( void * list ) )
]

{ #category : 'security' }
DsWindowsLibrary >> descriptorFrom: text into: address [
	"The 1 is the only version there is. Who asks frees the descriptor."

	^ self
		  ffiCall:
		  #( int ConvertStringSecurityDescriptorToSecurityDescriptorW #( void #* text #, uint32 1 #, void #* address #, NULL ) )
		  library: 'advapi32.dll'
]

{ #category : 'handles' }
DsWindowsLibrary >> free: address [
	"What some functions allocate for who calls them."

	^ self ffiCall: #( void * LocalFree #( void * address ) )
]

{ #category : 'processes' }
DsWindowsLibrary >> information: kind ofJob: job into: buffer size: size [

	^ self ffiCall: #( int QueryInformationJobObject #( void * job , uint32 kind , void * buffer , uint32 size , NULL ) )
]

{ #category : 'processes' }
DsWindowsLibrary >> information: kind ofProcess: process into: buffer size: size needed: needed [

	^ self
		  ffiCall:
		  #( uint32 NtQueryInformationProcess #( void #* process #, uint32 kind #, void #* buffer #, uint32 size #, void #* needed ) )
		  library: 'ntdll.dll'
]

{ #category : 'security' }
DsWindowsLibrary >> information: kind ofToken: token into: buffer size: size needed: needed [

	^ self
		  ffiCall: #( int GetTokenInformation #( void #* token #, uint32 kind #, void #* buffer #, uint32 size #, void #* needed ) )
		  library: 'advapi32.dll'
]

{ #category : 'processes' }
DsWindowsLibrary >> initializeAttributes: list count: count size: size [

	^ self ffiCall: #( int InitializeProcThreadAttributeList #( void * list , uint32 count , uint32 0 , void * size ) )
]

{ #category : 'processes' }
DsWindowsLibrary >> is: process inJob: job into: answer [

	^ self ffiCall: #( int IsProcessInJob #( void * process , void * job , void * answer ) )
]

{ #category : 'errors' }
DsWindowsLibrary >> lastError [

	^ self ffiCall: #( uint32 GetLastError #( ) )
]

{ #category : 'libraries' }
DsWindowsLibrary >> loadLibrary: path flags: flags [

	^ self ffiCall: #( void * LoadLibraryExW #( void * path , NULL , uint32 flags ) )
]

{ #category : 'processes' }
DsWindowsLibrary >> memoryOf: process into: counters size: size [

	^ self ffiCall: #( int K32GetProcessMemoryInfo #( void * process , void * counters , uint32 size ) )
]

{ #category : 'sockets' }
DsWindowsLibrary >> newSocket [
	"For TCP. It fails before this image has made its first Socket, which starts the library."

	^ self ffiCall: #( void #* socket #( int 2 #, int 1 #, int 6 ) ) library: 'ws2_32.dll'
]

{ #category : 'processes' }
DsWindowsLibrary >> openJob: name access: access [
	"Answer a null address when nobody has a handle of such a job."

	^ self ffiCall: #( void * OpenJobObjectW #( uint32 access , int 0 , void * name ) )
]

{ #category : 'processes' }
DsWindowsLibrary >> openProcess: pid access: access [
	"Answer a null address when there is no such process, or when it is not ours."

	^ self ffiCall: #( void * OpenProcess #( uint32 access , int 0 , uint32 pid ) )
]

{ #category : 'security' }
DsWindowsLibrary >> openTokenOf: process access: access into: token [

	^ self ffiCall: #( int OpenProcessToken #( void #* process #, uint32 access #, void #* token ) ) library: 'advapi32.dll'
]

{ #category : 'random' }
DsWindowsLibrary >> randomBytes: bytes count: count [
	"The 2 asks for the generator that the system prefers. Answer 0 when all is well."

	^ self ffiCall: #( uint32 BCryptGenRandom #( NULL #, void #* bytes #, uint32 count #, uint32 2 ) ) library: 'bcrypt.dll'
]

{ #category : 'security' }
DsWindowsLibrary >> setSecurityOf: path parts: parts to: descriptor [

	^ self ffiCall: #( int SetFileSecurityW #( void #* path #, uint32 parts #, void #* descriptor ) ) library: 'advapi32.dll'
]

{ #category : 'processes' }
DsWindowsLibrary >> terminate: process code: code [

	^ self ffiCall: #( int TerminateProcess #( void * process , uint32 code ) )
]

{ #category : 'security' }
DsWindowsLibrary >> textOfUser: user into: address [
	"Who asks frees the text."

	^ self ffiCall: #( int ConvertSidToStringSidW #( void #* user #, void #* address ) ) library: 'advapi32.dll'
]

{ #category : 'processes' }
DsWindowsLibrary >> timesOf: process created: created ended: ended kernel: kernel user: user [

	^ self ffiCall: #( int GetProcessTimes #( void * process , void * created , void * ended , void * kernel , void * user ) )
]

{ #category : 'processes' }
DsWindowsLibrary >> updateAttributes: list attribute: attribute value: value size: size [
	"The list keeps the address of the value."

	^ self ffiCall: #( int UpdateProcThreadAttribute #( void * list , uint32 0 , size_t attribute , void * value , size_t size , NULL , NULL ) )
]

{ #category : 'handles' }
DsWindowsLibrary >> waitFor: handle milliseconds: limit [
	"Answer 0 when what the handle stands for has ended."

	^ self ffiCall: #( uint32 WaitForSingleObject #( void * handle , uint32 limit ) )
]

{ #category : 'accessing - platform' }
DsWindowsLibrary >> win32LibraryName [

	^ 'kernel32.dll'
]
