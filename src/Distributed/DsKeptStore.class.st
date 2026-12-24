"
I am the partitions that a worker keeps in its memory, up to a limit. To make room I put away the one that was not used for the longest time, in a file when its collection wants that. I never put away a partition to make room for another one of the same collection: a job that goes over all of them would find none.

The chunks are the bytes that would be in a file between two stages. So their size is known, and no task can change an element of them.

I remember what changed until the worker tells the pool.

	store := DsKeptStore directory: aDirectory holder: { aDirectory fullName. 'worker-1' } memory: [ DsMemory new ].
	(store reserve: 100 for: aKeepStep) ifTrue: [ store add: aKeptData ].
	store pieceOf: aKeepStep id index: 1.
	store takeChanges
"
Class {
	#name : 'DsKeptStore',
	#superclass : 'Object',
	#instVars : [
		'directory',
		'memory',
		'holder',
		'bytes',
		'entries',
		'dropped',
		'changes',
		'clock',
		'lock'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'instance creation' }
DsKeptStore class >> directory: aDirectory holder: aPlace memory: aBlock [
	"The block answers the DsMemory of the worker, which is made with its first task."

	^ self new
		  setDirectory: aDirectory holder: aPlace memory: aBlock;
		  yourself
]

{ #category : 'accessing' }
DsKeptStore class >> directoryNameOf: id [
	"Where the files of a collection are, in each storage."

	^ 'kept-' , id printString
]

{ #category : 'keeping' }
DsKeptStore >> add: aData [
	"All of the partition is there, and its bytes were reserved."

	lock critical: [
			(dropped includes: aData id) ifTrue: [ ^ self addBytes: aData bytes negated ].
			self removeEntry: aData key.
			entries at: aData key put: aData.
			aData lastUse: self tick.
			aData serial: aData lastUse.
			self changed: #memory data: aData with: (self partOf: aData) ]
]

{ #category : 'private' }
DsKeptStore >> addBytes: anInteger [
	"What I hold is not the task's: it may fill as much of the rest as before."

	bytes := bytes + anInteger.
	memory value kept: bytes
]

{ #category : 'keeping' }
DsKeptStore >> addFile: aFile rows: rows for: aStep index: index [
	"The partition is in a file of mine."

	lock critical: [
			(dropped includes: aStep id) ifTrue: [
					aFile delete.
					^ self removeFilesOf: aStep id ].
			changes add: {
					#disk.
					aStep id.
					index.
					rows.
					aFile bytes.
					(aFile partIn: holder first) } ]
]

{ #category : 'accessing' }
DsKeptStore >> bytes [
	"How much I hold, with what is being written."

	^ bytes
]

{ #category : 'private' }
DsKeptStore >> changed: aKind data: aData with: anObject [

	changes add: {
			aKind.
			aData id.
			aData index.
			aData rows.
			aData bytes.
			anObject }
]

{ #category : 'reading' }
DsKeptStore >> chunk: anInteger of: aMemoryPart [
	"For another worker. Answer the bytes, or nil when I do not have them."

	^ (self dataOf: aMemoryPart) ifNotNil: [ :data | data chunkAt: anInteger ]
]

{ #category : 'reading' }
DsKeptStore >> dataOf: aMemoryPart [
	"Answer the partition, or nil when I do not have it, or have another cut of it."

	| data |
	data := self dataOf: aMemoryPart id index: aMemoryPart index.
	^ (data isNotNil and: [ data serial = aMemoryPart serial ]) ifTrue: [ data ]
]

{ #category : 'reading' }
DsKeptStore >> dataOf: id index: index [
	"Answer the partition, or nil when I do not have it. It is the last that I put away now."

	^ lock critical: [
			  entries
				  at: {
						  id.
						  index }
				  ifPresent: [ :data |
						  data lastUse: self tick.
						  data ]
				  ifAbsent: [ nil ] ]
]

{ #category : 'keeping' }
DsKeptStore >> directoryNameOf: id [

	^ self class directoryNameOf: id
]

{ #category : 'dropping' }
DsKeptStore >> drop: id [
	"Nobody needs this content any more, and nobody will: a task that still writes some of it leaves nothing."

	lock critical: [
			dropped add: id.
			entries keys select: [ :each | each first = id ] thenDo: [ :each | self removeEntry: each ] ].
	self removeFilesOf: id
]

{ #category : 'accessing' }
DsKeptStore >> holder [
	"The storage and the name of my worker."

	^ holder
]

{ #category : 'initialization' }
DsKeptStore >> initialize [

	super initialize.
	lock := Mutex new.
	entries := Dictionary new.
	dropped := Set new.
	changes := OrderedCollection new.
	bytes := 0.
	clock := 0
]

{ #category : 'testing' }
DsKeptStore >> isPlace: aPlace [

	^ holder = aPlace
]

{ #category : 'keeping' }
DsKeptStore >> newFileOf: id index: index [
	"Answer a file that no other worker writes."

	^ DsKeptFile on: directory / (self directoryNameOf: id) / ('{1}-{2}-{3}' format: {
				   index.
				   DsLibC uniqueInstance processId.
				   DsRun nextFileNumber })
]

{ #category : 'reading' }
DsKeptStore >> partOf: aData [

	^ DsMemoryPart holder: holder data: aData
]

{ #category : 'reading' }
DsKeptStore >> pieceOf: id index: index [
	"Answer how a task of my worker reads the partition, or nil when I do not have it."

	^ (self dataOf: id index: index) ifNotNil: [ :data | DsKeptPiece part: (self partOf: data) ]
]

{ #category : 'private' }
DsKeptStore >> putAway: aData [
	"Out of the memory, to a file when its collection wants that. What cannot be written is computed again."

	| file |
	self removeEntry: aData key.
	aData goesToDisk ifFalse: [ ^ self changed: #gone data: aData with: nil ].
	file := self newFileOf: aData id index: aData index.
	[
		file writeAll: aData chunks.
		file close.
		self changed: #disk data: aData with: (file partIn: holder first) ]
		on: Error
		do: [ :error |
				file delete.
				self changed: #gone data: aData with: nil ]
]

{ #category : 'private' }
DsKeptStore >> putAway: size besides: id [
	"Free that many bytes, or answer false and free none."

	| others missing |
	others := (entries values select: [ :each | each id ~= id ]) sort: [ :a :b | a lastUse <= b lastUse ].
	size > (others inject: 0 into: [ :sum :each | sum + each bytes ]) ifTrue: [ ^ false ].
	missing := size.
	others do: [ :each |
			missing > 0 ifFalse: [ ^ true ].
			self putAway: each.
			missing := missing - each bytes ].
	^ true
]

{ #category : 'keeping' }
DsKeptStore >> release: size [
	"What was reserved is not kept."

	size = 0 ifTrue: [ ^ self ].
	lock critical: [ self addBytes: size negated ]
]

{ #category : 'private' }
DsKeptStore >> removeEntry: aKey [

	(entries removeKey: aKey ifAbsent: [ nil ]) ifNotNil: [ :data | self addBytes: data bytes negated ]
]

{ #category : 'dropping' }
DsKeptStore >> removeFilesOf: id [

	[ (directory / (self directoryNameOf: id)) ensureDeleteAll ]
		on: Error
		do: [ :error | "Another worker removes the same files. The rest goes with the storage" ]
]

{ #category : 'keeping' }
DsKeptStore >> reserve: size for: aStep [
	"Answer whether that many bytes more may be kept. Put away partitions of other collections for it, those that were not used for the longest time first."

	^ lock critical: [
			  | missing hasRoom |
			  missing := bytes + size - (aStep limit ifNil: [ memory value roomForKept ]).
			  hasRoom := missing <= 0 or: [ self putAway: missing besides: aStep id ].
			  hasRoom ifTrue: [ self addBytes: size ].
			  hasRoom ]
]

{ #category : 'initialization' }
DsKeptStore >> setDirectory: aDirectory holder: aPlace memory: aBlock [

	directory := aDirectory.
	holder := aPlace.
	memory := aBlock
]

{ #category : 'accessing' }
DsKeptStore >> takeChanges [
	"Answer what changed since the last time, for the pool."

	changes ifEmpty: [ ^ #(  ) ].
	^ lock critical: [
			  | taken |
			  taken := changes asArray.
			  changes := OrderedCollection new.
			  taken ]
]

{ #category : 'private' }
DsKeptStore >> tick [

	^ clock := clock + 1
]
