"
I start one process on Windows, without a window. What it prints goes to a file.

	(DsWindowsStart words: { 'C:\Windows\System32\where.exe'. 'where' } log: 'where.log' asFileReference) start

The process gets the handles of the log and of an empty input, and no other one of this image: I list them. Otherwise it would hold the sockets of this image, and a connection would stay open after this image has closed it, or has died.

The log can be deleted and renamed while the process still writes to it, as on Unix.

The numbers in my methods are offsets in structures of the Windows API, for 64 bits: Pharo has no other virtual machine for Windows any more.
"
Class {
	#name : 'DsWindowsStart',
	#superclass : 'Object',
	#instVars : [
		'words',
		'log',
		'handles',
		'job',
		'environment'
	],
	#category : 'Distributed-System',
	#package : 'Distributed',
	#tag : 'System'
}

{ #category : 'instance creation' }
DsWindowsStart class >> words: aCollection log: aFileReference [

	^ self words: aCollection log: aFileReference job: nil
]

{ #category : 'instance creation' }
DsWindowsStart class >> words: aCollection log: aFileReference job: anAddressOrNil [
	"The first word is the path of the program. The process belongs to the job from its first moment, and inherits the handle."

	^ self new
		  setWords: aCollection log: aFileReference job: anAddressOrNil;
		  yourself
]

{ #category : 'private' }
DsWindowsStart >> attributeCount [

	^ job
		  ifNil: [ 1 ]
		  ifNotNil: [ 2 ]
]

{ #category : 'private' }
DsWindowsStart >> commandLine [

	^ String space join: (words collect: [ :each | self quoted: each ])
]

{ #category : 'operations' }
DsWindowsStart >> hideTemporaryDirectory [
	"The virtual machine writes each error that it prints also to a file with the number of the process, in the directory for temporary files, and nobody removes that file. The one of Pharo 13 does it at each start. It writes none when there is no such directory. The new process puts the right one back: see DsWindowsSystem>>#copyHasStarted."

	| hidden |
	hidden := DsWindowsSystem variableOfHiddenDirectory.
	environment := ByteArray streamContents: [ :stream |
			               OSEnvironment current asDictionary keysAndValuesDo: [ :name :value |
				               name asUppercase = 'TMP' ifFalse: [ self write: value to: name on: stream ] ].
			               self write: (OSEnvironment current at: 'TMP' ifAbsent: [ '' ]) to: hidden on: stream.
			               self write: (log parent / 'none') fullName to: 'TMP' on: stream.
			               stream nextPutAll: #[ 0 0 ] ]
]

{ #category : 'private' }
DsWindowsStart >> initialize: attributes [

	| size |
	size := ByteArray new: 8.
	size unsignedLongAt: 1 put: self sizeOfAttributes.
	(self library initializeAttributes: attributes count: self attributeCount size: size) = 0 ifTrue: [ self signalNotStarted ]
]

{ #category : 'accessing' }
DsWindowsStart >> library [

	^ DsWindowsLibrary uniqueInstance
]

{ #category : 'private' }
DsWindowsStart >> open: aPath access: access share: share disposition: disposition [
	"The 1 at 17 lets the new process inherit the handle."

	| security handle |
	security := ByteArray new: 24.
	security
		unsignedLongAt: 1 put: 24;
		unsignedLongAt: 17 put: 1.
	handle := self library
		          createFile: (DsSystem current wide: aPath)
		          access: access
		          share: share
		          security: security
		          disposition: disposition
		          attributes: 0.
	handle asInteger = 16rFFFFFFFFFFFFFFFF ifTrue: [ DsSystem current signalLastError: 'Cannot open ' , aPath ].
	handles add: handle.
	^ handle
]

{ #category : 'private' }
DsWindowsStart >> openInput [

	| read shared existing |
	read := 16r80000000.
	shared := 3.
	existing := 3.
	^ self
		  open: 'NUL'
		  access: read
		  share: shared
		  disposition: existing
]

{ #category : 'private' }
DsWindowsStart >> openLog [

	| write sharedAndDeletable always |
	write := 16r40000000.
	sharedAndDeletable := 7.
	always := 2.
	^ self
		  open: (DsSystem current pathOf: log)
		  access: write
		  share: sharedAndDeletable
		  disposition: always
]

{ #category : 'private' }
DsWindowsStart >> quoted: aString [
	"Answer the string as one word, as programs for Windows cut their command line: a backslash means itself, except before a quote."

	^ String streamContents: [ :stream |
			  | backslashes |
			  backslashes := 0.
			  stream nextPut: $".
			  aString do: [ :each |
					  each = $" ifTrue: [ stream next: backslashes + 1 put: $\ ].
					  backslashes := each = $\
						                 ifTrue: [ backslashes + 1 ]
						                 ifFalse: [ 0 ].
					  stream nextPut: each ].
			  stream
				  next: backslashes put: $\;
				  nextPut: $" ]
]

{ #category : 'private' }
DsWindowsStart >> set: aNumber of: attributes to: addresses in: memory [
	"The memory must stay until the process has started."

	addresses doWithIndex: [ :each :index | memory pointerAt: index - 1 * 8 + 1 put: each ].
	(self library
		 updateAttributes: attributes
		 attribute: aNumber
		 value: memory
		 size: addresses size * 8) = 0 ifTrue: [ self signalNotStarted ]
]

{ #category : 'initialization' }
DsWindowsStart >> setWords: aCollection log: aFileReference job: anAddressOrNil [

	words := aCollection.
	log := aFileReference.
	job := anAddressOrNil.
	environment := ExternalAddress null.
	handles := OrderedCollection new
]

{ #category : 'private' }
DsWindowsStart >> signalNotStarted [

	DsSystem current signalLastError: 'Cannot start ' , words first
]

{ #category : 'private' }
DsWindowsStart >> sizeOfAttributes [
	"The function answers false and says how much it needs."

	| size |
	size := ByteArray new: 8.
	self library initializeAttributes: ExternalAddress null count: self attributeCount size: size.
	^ size unsignedLongAt: 1
]

{ #category : 'operations' }
DsWindowsStart >> start [
	"Answer the DsWindowsProcess."

	^ [
		  | input output |
		  input := self openInput.
		  output := self openLog.
		  self startReading: input writing: output ] ensure: [ handles do: [ :each | self library closeHandle: each ] ]
]

{ #category : 'private' }
DsWindowsStart >> startReading: input writing: output [

	| inheritedHandles jobs |
	inheritedHandles := 16r20002.
	jobs := 16r2000D.
	^ ExternalAddress
		  allocateMemoryOfSizes: {
				  self sizeOfAttributes.
				  24.
				  8 }
		  during: [ :attributes :inherited :jobList |
				  self initialize: attributes.
				  [
					  self
						  set: inheritedHandles
						  of: attributes
						  to: ({
								   input.
								   output.
								   job } reject: [ :each | each isNil ])
						  in: inherited.
					  job ifNotNil: [ self set: jobs of: attributes to: { job } in: jobList ].
					  self startWith: (self startupReading: input writing: output attributes: attributes) ] ensure: [
					  self library deleteAttributes: attributes ] ]
]

{ #category : 'private' }
DsWindowsStart >> startWith: startup [

	| information noWindow withAttributes withWideEnvironment |
	noWindow := 16r08000000.
	withAttributes := 16r00080000.
	withWideEnvironment := 16r00000400.
	information := ByteArray new: 24.
	(self library
		 createProcess: (DsSystem current wide: self commandLine)
		 flags: noWindow + withAttributes + withWideEnvironment
		 environment: environment
		 startup: startup
		 into: information) = 0 ifTrue: [ self signalNotStarted ].
	self library closeHandle: (information pointerAt: 9).
	^ DsWindowsProcess pid: (information unsignedLongAt: 17) log: log handle: (information pointerAt: 1)
]

{ #category : 'private' }
DsWindowsStart >> startupReading: input writing: output attributes: attributes [
	"A STARTUPINFOEXW. The flag 16r100 says that it has handles."

	^ (ByteArray new: 112)
		  unsignedLongAt: 1 put: 112;
		  unsignedLongAt: 61 put: 16r100;
		  pointerAt: 81 put: input;
		  pointerAt: 89 put: output;
		  pointerAt: 97 put: output;
		  pointerAt: 105 put: attributes;
		  yourself
]

{ #category : 'private' }
DsWindowsStart >> write: aValue to: aName on: aStream [

	aStream nextPutAll: (DsSystem current wide: ('{1}={2}' format: {
					  aName.
					  aValue }))
]
