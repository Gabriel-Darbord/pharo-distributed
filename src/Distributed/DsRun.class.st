"
I am one run of one task, in the worker: where it writes, what it must do at the end, its memory and its counters. When the task ends, well or not, I close its files and remove those that nobody will read.

	run := DsRun directory: FileLocator temp / 'run' memory: DsMemory new.
	run execute: [ run newFile ]
"
Class {
	#name : 'DsRun',
	#superclass : 'Object',
	#instVars : [
		'directory',
		'memory',
		'finishers',
		'closers',
		'stopping',
		'counters',
		'temporaries',
		'storage',
		'name',
		'fetcher',
		'position',
		'keptStore',
		'partition',
		'needsAll'
	],
	#classVars : [
		'FileNumber',
		'Opening'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsRun class >> directory: aDirectory memory: aMemory [
	"Files go to the directory, which need not exist."

	^ self new
		  setDirectory: aDirectory memory: aMemory;
		  yourself
]

{ #category : 'class initialization' }
DsRun class >> initialize [

	self reset
]

{ #category : 'private' }
DsRun class >> nextFileNumber [

	^ FileNumber := (FileNumber ifNil: [ 0 ]) + 1
]

{ #category : 'operations' }
DsRun class >> open: aBlock [
	"Evaluate a block that opens a file and remembers its stream. #terminate: does not end the process meanwhile: nobody could close the file then, and on Windows it could not be removed.
	Two processes do not wait for that. One that is already ending may be the one for which #terminate: waits. And nobody can end a DsUndisturbed, for whose lock that one may wait."

	^ (Processor activeProcess isTerminating or: [ DsUndisturbed current isNotNil ])
		  ifTrue: [ aBlock value ]
		  ifFalse: [ Opening critical: aBlock ]
]

{ #category : 'class initialization' }
DsRun class >> reset [
	"The image may be a copy of one where a process was opening a file. That process does not run here."

	Opening := DsLock new
]

{ #category : 'operations' }
DsRun class >> suspend: aProcess [
	"Stop a process that runs a task for good, without the end that it would have, but not while it opens a file: see #terminate:. A file of Hadoop may take long to open, and is not on this machine: so wait for a second at most."

	| isDone |
	isDone := Semaphore new.
	[
		Opening critical: [ aProcess suspend ].
		isDone signal ] forkNamed: 'Stopping a task'.
	(isDone waitTimeoutMilliseconds: 1000) ifTrue: [ aProcess suspend ]
]

{ #category : 'operations' }
DsRun class >> terminate: aProcess [
	"End a process that runs a task, but not while it opens a file."

	Opening critical: [ aProcess terminate ]
]

{ #category : 'operations' }
DsRun >> atEnd: aBlock [
	"Evaluate the block when the piece has been read. The steps ask from the last one to the first, and the elements that the end of a step gives go through the steps after it: so the last to ask is the first to end."

	finishers addFirst: aBlock
]

{ #category : 'files' }
DsRun >> canReach: aStorage [

	^ fetcher isNotNil and: [ fetcher canReach: aStorage ]
]

{ #category : 'reading' }
DsRun >> chunk: anInteger of: aMemoryPart [
	"From the memory of another worker. Answer nil when it is not there any more."

	^ fetcher ifNotNil: [ fetcher chunk: anInteger of: aMemoryPart ]
]

{ #category : 'operations' }
DsRun >> chunksOf: parts do: aBlock [
	"Give the records of each chunk of the parts, as an array."

	parts do: [ :part |
			| reader |
			reader := self readerOf: part.
			[ reader atEnd ] whileFalse: [ aBlock value: reader next ].
			self close: reader ]
]

{ #category : 'operations' }
DsRun >> close: anObject [
	"Close now what would be closed at the end. I forget it only when it is closed: a task that is cancelled meanwhile closes it at the end."

	[ anObject close ]
		on: Error
		do: [ :error |
				closers remove: anObject ifAbsent: [ ].
				error pass ].
	closers remove: anObject ifAbsent: [ ]
]

{ #category : 'operations' }
DsRun >> closeAtEnd: anObject [

	closers add: anObject.
	^ anObject
]

{ #category : 'accessing' }
DsRun >> counters [

	^ counters
]

{ #category : 'private' }
DsRun >> ensureDirectory [

	[ directory ensureCreateDirectory ]
		on: DirectoryExists
		do: [ :error | "Another worker made it at the same moment" ]
]

{ #category : 'operations' }
DsRun >> execute: aBlock [
	"Answer what the block answers. Whatever happens, leave no open file and none that nobody will read."

	| start |
	start := Time microsecondClockValue.
	^ aBlock ensure: [
			  counters milliseconds: Time microsecondClockValue - start // 1000.
			  closers do: [ :each | each close ].
			  temporaries do: [ :each | each ensureDelete ] ]
]

{ #category : 'accessing' }
DsRun >> fetcher: aFetcher [
	"It reads what is in another storage than mine."

	fetcher := aFetcher
]

{ #category : 'running' }
DsRun >> finishingSteps: aBlock [
	"The block reads a piece. Afterwards the steps that it prepared end. A step may read a piece of its own, whose steps end first."

	| outer |
	outer := finishers.
	finishers := OrderedCollection new.
	aBlock value.
	finishers do: [ :each | each value ].
	finishers := outer
]

{ #category : 'reading' }
DsRun >> hasStorage: aStorage [
	"Whether I can read its files myself."

	^ aStorage = storage
]

{ #category : 'accessing' }
DsRun >> isMemoryShort [

	counters memory: (counters memory max: memory used).
	^ memory isShort
]

{ #category : 'files' }
DsRun >> keep: aFile [
	"The file is a result: it stays when the task ends."

	temporaries remove: aFile
]

{ #category : 'accessing' }
DsRun >> keptStore [
	"The DsKeptStore of my worker."

	^ keptStore
]

{ #category : 'accessing' }
DsRun >> keptStore: aStore [

	keptStore := aStore
]

{ #category : 'accessing' }
DsRun >> name [

	^ name
]

{ #category : 'accessing' }
DsRun >> name: aString [
	"What the names of my files begin with."

	name := aString
]

{ #category : 'accessing' }
DsRun >> needsAll [
	"Whether all the elements are wanted. If not, no step may ask for one before the one before it has gone to the end: it could be one that fails, and that nobody wants."

	^ needsAll
]

{ #category : 'accessing' }
DsRun >> needsAll: aBoolean [

	needsAll := aBoolean
]

{ #category : 'files' }
DsRun >> newFile [
	"Answer a file that does not exist and is removed at the end. A task may run twice, even in one worker: each run has its own files."

	self ensureDirectory.
	^ self temporary: directory / ('{1}-{2}-{3}' format: {
				   name.
				   DsSystem current processId.
				   self class nextFileNumber })
]

{ #category : 'accessing' }
DsRun >> partition [
	"The number of the partition that the task computes, the same one each time that it runs."

	^ partition
]

{ #category : 'accessing' }
DsRun >> partition: anInteger [

	partition := anInteger
]

{ #category : 'accessing' }
DsRun >> position [
	"The place of the piece that is read among those of its branch."

	^ position
]

{ #category : 'accessing' }
DsRun >> position: anInteger [

	position := anInteger
]

{ #category : 'files' }
DsRun >> read: aPart from: offset size: size [
	"From the storage of another worker. Answer nil when it is lost."

	^ fetcher ifNotNil: [
			  fetcher
				  read: aPart path
				  of: aPart storage
				  from: offset
				  size: size ]
]

{ #category : 'reading' }
DsRun >> readerOf: aPart [

	^ self closeAtEnd: (aPart readerIn: self)
]

{ #category : 'initialization' }
DsRun >> setDirectory: aDirectory memory: aMemory [

	directory := aDirectory.
	memory := aMemory.
	name := 'run'.
	partition := 1.
	position := 1.
	needsAll := true.
	storage := aDirectory fullName.
	finishers := OrderedCollection new.
	closers := OrderedCollection new.
	temporaries := OrderedCollection new.
	counters := DsCounters new.
	stopping := [ ]
]

{ #category : 'operations' }
DsRun >> stop [
	"No element is wanted any more. I do not return."

	stopping value
]

{ #category : 'accessing' }
DsRun >> storage [

	^ storage
]

{ #category : 'accessing' }
DsRun >> storage: aString [
	"The identifier of the storage that holds my directory."

	storage := aString
]

{ #category : 'files' }
DsRun >> temporary: aFile [
	"The file is removed at the end, unless it is kept."

	^ temporaries add: aFile
]

{ #category : 'operations' }
DsRun >> untilStopped: aBlock [
	"Evaluate the block, up to its end or to #stop."

	stopping := [ ^ self ].
	aBlock value
]
