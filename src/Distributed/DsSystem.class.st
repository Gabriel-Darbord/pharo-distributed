"
I am what the library needs from the operating system: processes, a private directory, random bytes, and libraries. No other class asks which system it is on.

	DsSystem current processId.
	DsSystem current isRunning: 4711

I have a form for Unix, one for macOS, which differs from it in a few things, and one for Windows.
"
Class {
	#name : 'DsSystem',
	#superclass : 'Object',
	#category : 'Distributed-System',
	#package : 'Distributed',
	#tag : 'System'
}

{ #category : 'accessing' }
DsSystem class >> current [
	"The system that this image runs on now."

	^ OSPlatform current distributedSystem
]

{ #category : 'libraries' }
DsSystem >> canLoad: aString [
	"The name or the path of a library. One that loads stays loaded."

	^ self subclassResponsibility
]

{ #category : 'files' }
DsSystem >> checkImageIn: aDirectory [
	"Signal an error when its path is too long for an image that the virtual machine writes there and starts."

	
]

{ #category : 'processes' }
DsSystem >> commandOf: pid [
	"Answer the command that started a process, or nil when none has this number."

	^ self subclassResponsibility
]

{ #category : 'processes' }
DsSystem >> copyHasStarted [
	"This image is a copy that has just started: put back what #startCopy:image:log:group: changed for it."

	
]

{ #category : 'processes' }
DsSystem >> groupOf: aDirectory [
	"The processes on this machine of the pool that has this directory."

	^ DsProcessGroup directory: aDirectory
]

{ #category : 'files' }
DsSystem >> insist: aBlock [
	"Delete, rename or read files that another process may have open. Answer what the block answers."

	^ aBlock value
]

{ #category : 'sockets' }
DsSystem >> isFree: aPort on: anAddress [
	"Whether nobody listens there, as far as the system does not say it itself when somebody tries. The address is four bytes."

	^ true
]

{ #category : 'processes' }
DsSystem >> isRunning: pid [

	^ self subclassResponsibility
]

{ #category : 'processes' }
DsSystem >> isRunning: pid since: aDateAndTime [
	"Whether the process that had this number at that time still runs."

	^ self isRunning: pid
]

{ #category : 'processes' }
DsSystem >> kill: pid [
	"End the process at once. It can do nothing about it."

	self subclassResponsibility
]

{ #category : 'libraries' }
DsSystem >> libraryFilesOf: aName version: aString [
	"Where a library of OpenSSL may be, the best first."

	^ self subclassResponsibility
]

{ #category : 'files' }
DsSystem >> makePrivate: aFileReference [
	"Let only the user of this process read, write or enter the directory."

	self subclassResponsibility
]

{ #category : 'accessing' }
DsSystem >> name [
	"For people."

	^ OSPlatform current platformFamily asString
]

{ #category : 'libraries' }
DsSystem >> openSSLAdvice [
	"What to do when there is no OpenSSL."

	^ 'Install OpenSSL 3'
]

{ #category : 'processes' }
DsSystem >> processId [
	"The number of the process that runs this image."

	^ self subclassResponsibility
]

{ #category : 'random' }
DsSystem >> randomBytes: count [
	"Bytes that nobody can guess."

	^ self subclassResponsibility
]

{ #category : 'files' }
DsSystem >> removeWithOpenFiles: aDirectory [
	"Remove a directory where processes of this image that nobody needs any more may have files open."

	aDirectory ensureDeleteAll
]

{ #category : 'processes' }
DsSystem >> start: words image: anImageFile log: aLogFile group: aGroupOrNil [
	"Start a process without a window that does not end with this one, and answer its DsProcess. The words are its program and its arguments, among them the path of the image. It gets no open file and no socket of this process: a child that kept a socket would keep the connection open after this process has closed it, or has died."

	^ self subclassResponsibility
]

{ #category : 'processes' }
DsSystem >> startCopy: words image: anImageFile log: aLogFile group: aGroupOrNil [
	"As #start:image:log:group:, for an image that a DsImageCopy wrote. That image sends #copyHasStarted before its action, so I may start it in a special way."

	^ self
		  start: words
		  image: anImageFile
		  log: aLogFile
		  group: aGroupOrNil
]
