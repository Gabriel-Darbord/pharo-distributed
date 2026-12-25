"
I am Windows. I call its own functions: there is no shell between this image and what it starts, and no C library that behaves as on Unix.

	DsSystem current isRunning: 4711

Windows gives the number of a process that has ended to a new one very soon. So I keep the handle of each process that I start (see DsWindowsProcess), and compare times where only a number is known.
"
Class {
	#name : 'DsWindowsSystem',
	#superclass : 'DsSystem',
	#category : 'Distributed-System',
	#package : 'Distributed',
	#tag : 'System'
}

{ #category : 'accessing' }
DsWindowsSystem class >> variableOfHiddenDirectory [
	"The variable of the environment where a copy finds the directory for temporary files that it was not shown."

	^ 'DISTRIBUTED_TMP'
]

{ #category : 'libraries' }
DsWindowsSystem >> canLoad: aString [
	"A path. The flags let the library find others next to it, and in no directory that anybody could write to."

	| nextToIt usualPlaces |
	nextToIt := 16r100.
	usualPlaces := 16r1000.
	^ (self library loadLibrary: (self wide: aString) flags: nextToIt + usualPlaces) isNull not
]

{ #category : 'files' }
DsWindowsSystem >> checkImageIn: aDirectory [
	"The virtual machine writes nothing and says nothing when the path has more bytes. Other files may have longer ones."

	| limit size |
	limit := 259 - '/copy-99999.image' size.
	size := aDirectory fullName utf8Encoded size.
	size > limit ifTrue: [
			DsError signal:
				('The path {1} is too long for an image: it takes {2} bytes in UTF-8, and Windows allows {3}. Choose a shorter one with #storageIn:'
					 format: {
							 aDirectory fullName.
							 size.
							 limit }) ]
]

{ #category : 'private' }
DsWindowsSystem >> closeFilesIn: aDirectory [
	"Those of this image. The memory of the image is the only list of them: a task opens files with any message it likes."

	| beginning |
	beginning := aDirectory asAbsolute canonicalize fullName , '\'.
	BinaryFileStream allInstances do: [ :each | (each closed not and: [ each name beginsWith: beginning ]) ifTrue: [ each close ] ]
]

{ #category : 'processes' }
DsWindowsSystem >> commandOf: pid [

	| ask |
	ask := 16r1000.
	^ self
		  withProcess: pid
		  access: ask
		  do: [ :process | self commandOfProcess: process ]
		  ifNone: [ nil ]
]

{ #category : 'private' }
DsWindowsSystem >> commandOfProcess: process [
	"The answer begins with the size of the text and its address, which is in the answer too. A command has at most 32767 characters."

	| commandLine size |
	commandLine := 60.
	size := 66000.
	^ ExternalAddress allocate: size bytesDuring: [ :buffer |
			  (self library
				   information: commandLine
				   ofProcess: process
				   into: buffer
				   size: size
				   needed: (ByteArray new: 4)) = 0 ifTrue: [ self textAt: (buffer pointerAt: 9) size: (buffer unsignedShortAt: 1) ] ]
]

{ #category : 'processes' }
DsWindowsSystem >> copyHasStarted [
	"Put the directory for temporary files back: see DsWindowsStart>>#hideTemporaryDirectory."

	| hidden directory |
	hidden := self class variableOfHiddenDirectory.
	directory := OSEnvironment current at: hidden ifAbsent: [ ^ self ].
	directory ifEmpty: [ OSEnvironment current removeKey: 'TMP' ] ifNotEmpty: [ OSEnvironment current at: 'TMP' put: directory ].
	OSEnvironment current removeKey: hidden
]

{ #category : 'processes' }
DsWindowsSystem >> end: process [
	"The process, as a handle. The code is what a shell on Unix answers for a process that got signal 9."

	self library terminate: process code: 137
]

{ #category : 'processes' }
DsWindowsSystem >> groupOf: aDirectory [

	^ DsWindowsJob directory: aDirectory
]

{ #category : 'files' }
DsWindowsSystem >> insist: aBlock [
	"Windows lets nobody delete or rename a file that is open elsewhere. A process that has just ended may have one open for some milliseconds more, and so may a scanner for viruses: try again for a while."

	| end |
	end := Time millisecondClockValue + 3000.
	[
		[ ^ aBlock value ]
			on: Error
			do: [ :error | Time millisecondClockValue > end ifTrue: [ error pass ] ].
		20 milliSeconds wait ] repeat
]

{ #category : 'processes' }
DsWindowsSystem >> isAlive: process [
	"The process, as a handle. Its number stays taken as long as somebody has a handle, also when it has ended."

	^ (self library waitFor: process milliseconds: 0) ~= 0
]

{ #category : 'sockets' }
DsWindowsSystem >> isFree: aPort on: anAddress [
	"The virtual machine asks Windows to share the port. Then two pools listen on the same one, and nobody knows which of them gets a worker. Also when one of them listens on all addresses, 0.0.0.0, Windows refuses nothing. So look first who listens. Port 0 is any that is free."

	| all |
	aPort = 0 ifTrue: [ ^ true ].
	all := #[ 0 0 0 0 ].
	self listenersDo: [ :address :port |
		(port = aPort and: [ address = anAddress or: [ address = all or: [ anAddress = all ] ] ]) ifTrue: [ ^ false ] ].
	^ true
]

{ #category : 'processes' }
DsWindowsSystem >> isRunning: pid [
	"The error 5 says that a process is there, of another user."

	| waitAndAsk denied |
	waitAndAsk := 16r101000.
	denied := 5.
	^ self
		  withProcess: pid
		  access: waitAndAsk
		  do: [ :process | self isAlive: process ]
		  ifNone: [ self library lastError = denied ]
]

{ #category : 'processes' }
DsWindowsSystem >> isRunning: pid since: aDateAndTime [
	"A process that started later has the number of one that has ended. The time of a file is cut to whole seconds: so a process that started within the next one counts as the same."

	| ask |
	ask := 16r1000.
	^ (self isRunning: pid) and: [
			  self
				  withProcess: pid
				  access: ask
				  do: [ :process | (self startOf: process) <= (aDateAndTime + 1 second) ]
				  ifNone: [ true ] ]
]

{ #category : 'processes' }
DsWindowsSystem >> kill: pid [

	| end |
	end := 1.
	self
		withProcess: pid
		access: end
		do: [ :process | self end: process ]
		ifNone: [ ]
]

{ #category : 'accessing' }
DsWindowsSystem >> library [

	^ DsWindowsLibrary uniqueInstance
]

{ #category : 'libraries' }
DsWindowsSystem >> libraryFilesOf: aName version: aString [
	"Next to the virtual machine, or where the installers for Windows put OpenSSL."

	| name directories |
	name := '{1}-{2}-x64.dll' format: {
			        aName.
			        (aString copyReplaceAll: '.' with: '_') }.
	directories := { Smalltalk vm binary parent } , (self programDirectories flatCollect: [ :each |
			                {
				                (each / 'OpenSSL-Win64' / 'bin').
				                (each / 'OpenSSL' / 'bin') } ]).
	^ directories collect: [ :each | (each / name) fullName ]
]

{ #category : 'private' }
DsWindowsSystem >> listenerTable [
	"It may grow between two questions: so ask until it fits."

	| size table code tooSmall |
	tooSmall := 122.
	size := ByteArray new: 4.
	table := ByteArray new: 4.
	[
		size unsignedLongAt: 1 put: table size.
		code := self library listenersInto: table size: size.
		code = tooSmall ] whileTrue: [ table := ByteArray new: (size unsignedLongAt: 1) + 240 ].
	code = 0 ifFalse: [ DsError signal: ('Cannot ask who listens on this machine: error {1} of Windows' format: { code }) ].
	^ table
]

{ #category : 'private' }
DsWindowsSystem >> listenersDo: aBlock [
	"Give the address, four bytes, and the port of each socket on this machine that waits for connections over IPv4. The table begins with their number, in 4 bytes. Then each has 24 bytes: its state, its address, its port, two that mean nothing here, and its process."

	| table |
	table := self listenerTable.
	1 to: (table unsignedLongAt: 1) do: [ :index |
			| row |
			row := index * 24 - 20.
			aBlock value: (table copyFrom: row + 5 to: row + 8) value: (table at: row + 9) * 256 + (table at: row + 10) ]
]

{ #category : 'files' }
DsWindowsSystem >> makePrivate: aFileReference [
	"The rules of the directory above do not count any more. What is made in this one gets its rules."

	| rules own |
	rules := 4.
	own := 16r80000000.
	self withDescriptor: ('D:P(A;OICI;FA;;;{1})' format: { self user }) do: [ :descriptor |
			(self library setSecurityOf: (self wide: (self pathOf: aFileReference)) parts: rules + own to: descriptor) = 0 ifTrue: [
				self signalLastError: ('Cannot make {1} private' format: { aFileReference fullName }) ] ]
]

{ #category : 'libraries' }
DsWindowsSystem >> openSSLAdvice [

	^ 'Use a virtual machine that brings its OpenSSL, as those of pharo.org do, or install OpenSSL 3 for 64 bits, for example with: winget install ShiningLight.OpenSSL.Light --version 3.6.2'
]

{ #category : 'converting' }
DsWindowsSystem >> pathOf: aFileReference [
	"The path for the functions of Windows. Without the prefix, a path has at most 260 characters."

	| path |
	path := aFileReference asAbsolute canonicalize fullName.
	^ (path size < 240 or: [ path beginsWith: '\\' ])
		  ifTrue: [ path ]
		  ifFalse: [ '\\?\' , path ]
]

{ #category : 'processes' }
DsWindowsSystem >> processId [

	^ self library currentProcessId
]

{ #category : 'private' }
DsWindowsSystem >> programDirectories [
	"Only an administrator can write there."

	^ (OSEnvironment current at: 'ProgramFiles' ifAbsent: [ nil ]) ifNil: [ #(  ) ] ifNotNil: [ :path | { path asFileReference } ]
]

{ #category : 'random' }
DsWindowsSystem >> randomBytes: count [

	| bytes |
	bytes := ByteArray new: count.
	(self library randomBytes: bytes count: count) = 0 ifFalse: [ DsError signal: 'Windows gives no random bytes' ].
	^ bytes
]

{ #category : 'files' }
DsWindowsSystem >> removeWithOpenFiles: aDirectory [
	"Nobody can remove a file that this image itself has open. A process that still runs may open one more: so close them again before each attempt."

	self insist: [
			self closeFilesIn: aDirectory.
			aDirectory ensureDeleteAll ]
]

{ #category : 'processes' }
DsWindowsSystem >> residentMemoryOf: process [
	"The process, as a handle."

	| size counters |
	size := 72.
	counters := ByteArray new: size.
	^ (self library memoryOf: process into: counters size: size) = 0 ifFalse: [ counters unsignedLongLongAt: 17 ]
]

{ #category : 'errors' }
DsWindowsSystem >> signalLastError: aString [
	"Windows says why with a number."

	| code |
	code := self library lastError.
	DsError signal: ('{1}: error {2} of Windows ({3})' format: {
				 aString.
				 code.
				 (OSPlatform current getErrorMessage: code) trimBoth })
]

{ #category : 'converting' }
DsWindowsSystem >> sizeOfText: anAddress [
	"In bytes, up to the zero."

	| size |
	size := 0.
	[ (anAddress unsignedShortAt: size + 1) = 0 ] whileFalse: [ size := size + 2 ].
	^ size
]

{ #category : 'processes' }
DsWindowsSystem >> start: words image: anImageFile log: aLogFile group: aGroup [

	^ (DsWindowsStart words: words log: aLogFile job: (aGroup ifNotNil: [ :job | job address ])) start
]

{ #category : 'processes' }
DsWindowsSystem >> startCopy: words image: anImageFile log: aLogFile group: aGroup [

	^ (DsWindowsStart words: words log: aLogFile job: (aGroup ifNotNil: [ :job | job address ]))
		  hideTemporaryDirectory;
		  start
]

{ #category : 'private' }
DsWindowsSystem >> startOf: process [
	"Windows counts tenths of microseconds since the beginning of 1601."

	| created others |
	created := ByteArray new: 8.
	others := ByteArray new: 8.
	self library
		timesOf: process
		created: created
		ended: others
		kernel: others
		user: others.
	^ (DateAndTime
		   year: 1601
		   month: 1
		   day: 1
		   hour: 0
		   minute: 0
		   second: 0
		   offset: 0 hours) + ((created unsignedLongLongAt: 1) * 100) nanoSeconds
]

{ #category : 'converting' }
DsWindowsSystem >> textAt: anAddress size: bytes [

	^ ZnUTF16Encoder new
		  beLittleEndian;
		  decodeBytes: (anAddress copyFrom: 1 to: bytes)
]

{ #category : 'private' }
DsWindowsSystem >> textOfUser: user [

	| address text |
	address := ByteArray new: 8.
	(self library textOfUser: user into: address) = 0 ifTrue: [ self signalLastError: 'Cannot ask who runs this image' ].
	text := address pointerAt: 1.
	^ [ self textAt: text size: (self sizeOfText: text) ] ensure: [ self library free: text ]
]

{ #category : 'accessing' }
DsWindowsSystem >> user [
	"The number of the user of this process, as text."

	| ask token |
	ask := 8.
	token := ByteArray new: 8.
	(self library openTokenOf: self library currentProcess access: ask into: token) = 0 ifTrue: [
		self signalLastError: 'Cannot ask who runs this image' ].
	^ [ self userOfToken: (token pointerAt: 1) ] ensure: [ self library closeHandle: (token pointerAt: 1) ]
]

{ #category : 'private' }
DsWindowsSystem >> userOfToken: token [
	"The answer begins with the address of the number, which follows. 256 bytes are more than it can need."

	| user |
	user := 1.
	^ ExternalAddress allocate: 256 bytesDuring: [ :buffer |
			  (self library
				   information: user
				   ofToken: token
				   into: buffer
				   size: 256
				   needed: (ByteArray new: 4)) = 0 ifTrue: [ self signalLastError: 'Cannot ask who runs this image' ].
			  self textOfUser: (buffer pointerAt: 1) ]
]

{ #category : 'converting' }
DsWindowsSystem >> wide: aString [
	"The text as the functions of Windows take it."

	^ (ZnUTF16Encoder new
		   beLittleEndian;
		   encodeString: aString) , #[ 0 0 ]
]

{ #category : 'private' }
DsWindowsSystem >> withDescriptor: rules do: aBlock [
	"The rules are in the language of Windows for them (SDDL)."

	| address |
	address := ByteArray new: 8.
	(self library descriptorFrom: (self wide: rules) into: address) = 0 ifTrue: [
		self signalLastError: 'Cannot read the rules ' , rules ].
	[ aBlock value: (address pointerAt: 1) ] ensure: [ self library free: (address pointerAt: 1) ]
]

{ #category : 'private' }
DsWindowsSystem >> withProcess: pid access: access do: aBlock ifNone: anotherBlock [
	"Give the block a handle, or evaluate the other one when there is no process with this number that we may ask."

	| process |
	process := self library openProcess: pid access: access.
	process isNull ifTrue: [ ^ anotherBlock value ].
	^ [ aBlock value: process ] ensure: [ self library closeHandle: process ]
]
