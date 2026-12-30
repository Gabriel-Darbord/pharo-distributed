"
I am the partitions that a worker keeps in its memory, up to a limit. To make room I put away the one that was not used for the longest time, in a file when its collection wants that. I never put away a partition to make room for another one of the same collection: a job that goes over all of them would find none.

The chunks are the bytes that would be in a file between two stages. So their size is known, and no task can change an element of them.

I know my files too: a task that needs a partition which is in one of them reads it, and none is written twice. Another worker may write the same partition at the same moment. Then the pool takes one of the two files, and tells the other worker to discard its own.

I remember what changed until the worker tells the pool.

	store := DsKeptStore directory: aDirectory holder: { aDirectory fullName. 'worker-1' } memory: [ DsMemory new ].
	store limit: 1000000.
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
		'lock',
		'files',
		'unneeded',
		'limit'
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

{ #category : 'private' }
DsKeptStore class >> remove: aFileReference [
	"A file, or a directory of files. What cannot go yet stays."

	aFileReference isDirectory
		ifTrue: [ self removeDirectory: aFileReference ]
		ifFalse: [ self tryToRemove: aFileReference ]
]

{ #category : 'dropping' }
DsKeptStore class >> removeDirectoriesIn: aStorage besides: ids [
	"A worker that is killed may leave files of a collection that was dropped, which nobody knows of. Remove the directories of all collections but these."

	| names directories |
	names := ids collect: [ :each | self directoryNameOf: each ].
	directories := [ aStorage directories ]
		               on: Error
		               do: [ :error | "The storage is gone, and all of them with it" ^ self ].
	directories
		select: [ :each | (each basename beginsWith: 'kept-') and: [ (names includes: each basename) not ] ]
		thenDo: [ :each | self removeDirectory: each ]
]

{ #category : 'dropping' }
DsKeptStore class >> removeDirectory: aDirectory [
	"The pool and its workers may remove the same directory at the same moment. So whoever finds a file gone goes on with the next one: the others may be killed before they have finished."

	[ aDirectory files do: [ :each | self tryToRemove: each ] ]
		on: Error
		do: [ :error | "The directory went while I read it, or it was never there" ].
	self tryToRemove: aDirectory
]

{ #category : 'dropping' }
DsKeptStore class >> tryToRemove: aFileReference [

	[ aFileReference ensureDelete ]
		on: Error
		do: [ :error | "Somebody else was faster, or a task writes into the directory: then its worker removes it" ]
]

{ #category : 'keeping' }
DsKeptStore >> add: aData [
	"All of the partition is there, and its bytes were reserved. The limit may have become lower since then."

	lock critical: [
			(dropped includes: aData id)
				ifTrue: [ self addBytes: aData bytes negated ]
				ifFalse: [ self enter: aData ] ]
]

{ #category : 'private' }
DsKeptStore >> addBytes: anInteger [
	"What I hold is not the task's: it may fill as much of the rest as before."

	bytes := bytes + anInteger.
	memory value kept: bytes
]

{ #category : 'keeping' }
DsKeptStore >> addFile: aFile for: aStep index: index [
	"The partition is in a file of mine. One is enough: when I have another one already, the new one goes."

	| key |
	key := {
		       aStep id.
		       index }.
	lock critical: [
			(dropped includes: aStep id)
				ifTrue: [
						aFile delete.
						self removeFilesOf: aStep id ]
				ifFalse: [
						(self partAt: key) ifNil: [ self at: key putFile: aFile ] ifNotNil: [ :part |
								aFile delete.
								self changed: key toPart: part ] ] ]
]

{ #category : 'private' }
DsKeptStore >> at: aKey putFile: aFile [

	| part |
	part := aFile partIn: holder first.
	files at: aKey put: part.
	self changed: aKey toPart: part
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

{ #category : 'private' }
DsKeptStore >> changed: aKey toPart: aPart [

	changes add: {
			#disk.
			aKey first.
			aKey second.
			aPart rows.
			aPart bytes.
			aPart }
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
DsKeptStore >> discardFile: aPath [
	"Another worker wrote the same partition, and the pool takes that file. Nobody but me knows of this one. A task may be reading it, so it goes when that has ended."

	lock critical: [
			self forgetFile: aPath.
			unneeded add: aPath ]
]

{ #category : 'dropping' }
DsKeptStore >> drop: id [
	"Nobody needs this content any more, and nobody will: a task that still writes some of it leaves nothing."

	lock critical: [
			dropped add: id.
			entries keys select: [ :each | each first = id ] thenDo: [ :each | self removeEntry: each ].
			files keys select: [ :each | each first = id ] thenDo: [ :each | files removeKey: each ] ].
	self removeFilesOf: id
]

{ #category : 'private' }
DsKeptStore >> enter: aData [

	self removeEntry: aData key.
	entries at: aData key put: aData.
	aData lastUse: self tick.
	aData serial: aData lastUse.
	self changed: #memory data: aData with: (self partOf: aData).
	self putAwayWhatIsOver
]

{ #category : 'private' }
DsKeptStore >> filePartOf: id index: index [
	"Answer the DsPart of my file for the partition, or nil. The pool may have forgotten the file, when somebody could not read it: so I tell of it again."

	| key |
	key := {
		       id.
		       index }.
	^ lock critical: [
			  (self partAt: key) ifNotNil: [ :part |
					  self changed: key toPart: part.
					  part ] ]
]

{ #category : 'dropping' }
DsKeptStore >> forgetFile: aPath [
	"It cannot be read, or is not to be read any more."

	lock critical: [ files keys select: [ :each | (files at: each) path = aPath ] thenDo: [ :each | files removeKey: each ] ]
]

{ #category : 'accessing' }
DsKeptStore >> holder [
	"The storage and the name of my worker."

	^ holder
]

{ #category : 'initialization' }
DsKeptStore >> initialize [

	super initialize.
	lock := DsLock new.
	entries := Dictionary new.
	files := Dictionary new.
	unneeded := OrderedCollection new.
	dropped := Set new.
	changes := OrderedCollection new.
	bytes := 0.
	clock := 0
]

{ #category : 'testing' }
DsKeptStore >> isPlace: aPlace [

	^ holder = aPlace
]

{ #category : 'accessing' }
DsKeptStore >> limit: bytesOrNil [
	"How much I may hold, or nil for what the worker finds right. What is over a lower limit leaves with #putAwayWhatIsOver, which may write files and so takes a while."

	limit := bytesOrNil
]

{ #category : 'keeping' }
DsKeptStore >> newFileOf: id index: index [
	"Answer a file that no other worker writes."

	^ DsKeptFile on: directory / (self directoryNameOf: id) / ('{1}-{2}-{3}' format: {
				   index.
				   DsSystem current processId.
				   DsRun nextFileNumber })
]

{ #category : 'private' }
DsKeptStore >> partAt: aKey [
	"Answer the DsPart of my file for this partition, or nil. Somebody may have removed the file."

	^ files
		  at: aKey
		  ifPresent: [ :part |
				  part path asFileReference exists
					  ifTrue: [ part ]
					  ifFalse: [
							  files removeKey: aKey.
							  nil ] ]
		  ifAbsent: [ nil ]
]

{ #category : 'reading' }
DsKeptStore >> partOf: aData [

	^ DsMemoryPart holder: holder data: aData
]

{ #category : 'reading' }
DsKeptStore >> pieceOf: id index: index [
	"Answer how a task of my worker reads the partition, or nil when I do not have it."

	| data part |
	data := self dataOf: id index: index.
	part := data ifNil: [ self filePartOf: id index: index ] ifNotNil: [ self partOf: data ].
	^ part ifNotNil: [ DsKeptPiece part: part ]
]

{ #category : 'private' }
DsKeptStore >> putAway: aData [
	"Out of the memory, to a file when its collection wants that and it is in none yet. What cannot be written is computed again."

	| file |
	self removeEntry: aData key.
	aData goesToDisk ifFalse: [ ^ self changed: #gone data: aData with: nil ].
	(self partAt: aData key) ifNotNil: [ :part | ^ self changed: aData key toPart: part ].
	file := self newFileOf: aData id index: aData index.
	[
		file writeAll: aData chunks.
		file close.
		self at: aData key putFile: file ]
		on: Error
		do: [ :error |
				file delete.
				self changed: #gone data: aData with: nil ]
]

{ #category : 'private' }
DsKeptStore >> putAway: size besides: id [
	"Free that many bytes, or answer false and free none."

	| others |
	others := entries values select: [ :each | each id ~= id ].
	size > (others inject: 0 into: [ :sum :each | sum + each bytes ]) ifTrue: [ ^ false ].
	self putAway: size of: others.
	^ true
]

{ #category : 'private' }
DsKeptStore >> putAway: size of: someData [
	"Free that many bytes. Begin with what was not used for the longest time."

	| missing |
	missing := size.
	(someData sorted: [ :a :b | a lastUse <= b lastUse ]) do: [ :each |
			missing > 0 ifFalse: [ ^ self ].
			self putAway: each.
			missing := missing - each bytes ]
]

{ #category : 'keeping' }
DsKeptStore >> putAwayWhatIsOver [
	"The limit may be lower than it was."

	lock critical: [ entries ifNotEmpty: [ self putAway: bytes - self room of: entries values ] ]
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

	| kept |
	kept := directory / (self directoryNameOf: id).
	self class remove: kept.
	kept exists ifTrue: [ lock critical: [ unneeded add: kept fullName ] ]
]

{ #category : 'keeping' }
DsKeptStore >> reserve: size for: aStep [
	"Answer whether that many bytes more may be kept. Put away partitions of other collections for it, those that were not used for the longest time first."

	^ lock critical: [
			  | missing hasRoom |
			  missing := bytes + size - self room.
			  hasRoom := missing <= 0 or: [ self putAway: missing besides: aStep id ].
			  hasRoom ifTrue: [ self addBytes: size ].
			  hasRoom ]
]

{ #category : 'private' }
DsKeptStore >> room [
	"How many bytes I may hold."

	^ limit ifNil: [ memory value roomForKept ]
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

{ #category : 'dropping' }
DsKeptStore >> taskEnded [
	"No task runs now. So none writes what was dropped, and none reads a file that is not needed. A later task may still bring a partition of a collection that was dropped, for a job that began before that: the pool does not know it, and tells me again to drop it. On Windows a file that another worker reads stays: I try again after the next task."

	lock critical: [
			dropped := Set new.
			unneeded do: [ :each | self class remove: each asFileReference ].
			unneeded := unneeded select: [ :each | each asFileReference exists ] ]
]

{ #category : 'private' }
DsKeptStore >> tick [

	^ clock := clock + 1
]
