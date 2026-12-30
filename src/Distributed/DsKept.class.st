"
I am what the image of the pool knows of a collection that keeps its partitions: which of them are there, in the memory of which worker or in which file, how large they are and how often they were used. The elements stay in the workers.

	kept := (pool partition: (1 to: 1000000)) keep.
	kept sum.
	kept kept report

The number of a partition is its place among all that the collection can have. The first job that needs me says which numbers there are.

My id says which content I mean. When code changes I get a new one, and what was kept under the old one is forgotten.

Several processes ask me, so I have a lock.
"
Class {
	#name : 'DsKept',
	#superclass : 'Object',
	#instVars : [
		'pool',
		'id',
		'label',
		'goesToDisk',
		'records',
		'expected',
		'lock',
		'isDropped',
		'isPlanned'
	],
	#classVars : [
		'LastId'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'private' }
DsKept class >> nextId [

	^ LastId := (LastId ifNil: [ 0 ]) + 1
]

{ #category : 'instance creation' }
DsKept class >> pool: aPool label: aString goesToDisk: aBoolean [

	^ self new
		  setPool: aPool label: aString goesToDisk: aBoolean;
		  yourself
]

{ #category : 'accessing' }
DsKept >> bytesIn: aWorker [
	"How much memory the worker uses for me."

	^ self records inject: 0 into: [ :sum :each |
			  (each holders identityIncludes: aWorker)
				  ifTrue: [ sum + each bytes ]
				  ifFalse: [ sum ] ]
]

{ #category : 'changing' }
DsKept >> clear [
	"The workers are gone, and all that they had."

	lock critical: [ records := Dictionary new ]
]

{ #category : 'printing' }
DsKept >> countText [
	"How many partitions are there, of how many."

	^ self records size printString , (expected ifNil: [ '' ] ifNotNil: [ ' of ' , expected size printString ])
]

{ #category : 'accessing' }
DsKept >> diskBytes [

	^ self records inject: 0 into: [ :sum :each | each part ifNil: [ sum ] ifNotNil: [ :part | sum + part bytes ] ]
]

{ #category : 'changing' }
DsKept >> drop [
	"Nothing is kept from now on. The collection can still be computed."

	DsUndisturbed value: [
			lock critical: [
					isDropped := true.
					records := Dictionary new ].
			pool forgetKept: self ]
]

{ #category : 'planning' }
DsKept >> expect: indexes [
	"A job has seen what there is before me: these are the numbers of all my partitions."

	expected := indexes
]

{ #category : 'finalization' }
DsKept >> finalize [
	"Nobody holds the collection any more."

	self drop
]

{ #category : 'private' }
DsKept >> findRecord: index [
	"Answer the record of a partition that is there, or nil."

	^ records at: index ifPresent: [ :record | record isThere ifTrue: [ record ] ]
]

{ #category : 'changing' }
DsKept >> forget: index in: aPlace [
	"A worker did not find the partition in the memory of the one at this place."

	lock critical: [ records at: index ifPresent: [ :record | record forgetPlace: aPlace ] ]
]

{ #category : 'changing' }
DsKept >> forgetStorage: aStorage path: aPathOrNil [
	"The file cannot be read any more, or none of the storage."

	lock critical: [ records do: [ :each | each forgetStorage: aStorage path: aPathOrNil ] ]
]

{ #category : 'changing' }
DsKept >> forgetWorker: aWorker [
	"Its memory is gone."

	lock critical: [ records do: [ :each | each forgetWorker: aWorker ] ]
]

{ #category : 'accessing' }
DsKept >> goesToDisk [
	"Whether a partition that has no room in memory goes to a file. If not, it is computed again when it is needed."

	^ goesToDisk
]

{ #category : 'accessing' }
DsKept >> id [

	^ id
]

{ #category : 'planning' }
DsKept >> indexes [
	"The numbers of all my partitions, or nil when no job has needed me yet."

	^ expected
]

{ #category : 'initialization' }
DsKept >> initialize [

	super initialize.
	lock := DsLock new.
	isDropped := false.
	isPlanned := false.
	records := Dictionary new.
	id := self class nextId
]

{ #category : 'inspector' }
DsKept >> inspectionPartitions: aBuilder [

	<inspectorPresentationOrder: 0 title: 'Partitions'>
	^ DsUserInterface
		  tableOf: [ self records sort: [ :a :b | a bytes >= b bytes ] ]
		  columns: {
				  {
					  'Partition'.
					  [ :each | each index ] }.
				  {
					  'Records'.
					  [ :each | each rows ] }.
				  (DsJobReport bytes: [ :each | each bytes ] titled: 'Size').
				  {
					  'Uses'.
					  [ :each | each uses ] }.
				  {
					  'Place'.
					  [ :each | each placeText ] } }
		  for: nil
		  builder: aBuilder
]

{ #category : 'inspector' }
DsKept >> inspectionReport: aBuilder [

	<inspectorPresentationOrder: 1 title: 'Report'>
	^ aBuilder newText
		  text: self report;
		  beNotEditable;
		  yourself
]

{ #category : 'planning' }
DsKept >> isComplete [
	"Whether every partition is kept somewhere."

	^ expected isNotNil and: [ lock critical: [ expected allSatisfy: [ :each | (self findRecord: each) isNotNil ] ] ]
]

{ #category : 'testing' }
DsKept >> isDropped [

	^ isDropped
]

{ #category : 'testing' }
DsKept >> isEmpty [

	^ lock critical: [ records isEmpty ]
]

{ #category : 'testing' }
DsKept >> isIn: aStorage path: aPathOrNil [
	"Whether some of me is in the file, or in the storage."

	^ lock critical: [ records anySatisfy: [ :each | each isIn: aStorage path: aPathOrNil ] ]
]

{ #category : 'testing' }
DsKept >> isPlanned [
	"Whether a worker may know my id."

	^ isPlanned
]

{ #category : 'accessing' }
DsKept >> label [

	^ label
]

{ #category : 'accessing' }
DsKept >> memoryBytes [
	"How much memory the workers use for me, all of them together."

	^ self records inject: 0 into: [ :sum :each | sum + (each bytes * each holders size) ]
]

{ #category : 'planning' }
DsKept >> pieceAt: index for: aPlacement [
	"Answer how a task reads a partition, or nil when it is not there. The placement gets the places where the task should run."

	^ (self recordAt: index) ifNotNil: [ :record |
			  (record pieceFor: aPlacement) ifNotNil: [ :piece |
					  record addUse.
					  piece ] ]
]

{ #category : 'printing' }
DsKept >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: self countText;
		nextPutAll: ' partitions, ';
		nextPutAll: label;
		nextPut: $)
]

{ #category : 'planning' }
DsKept >> recordAt: index [
	"Answer what is known of a partition that is there, or nil."

	^ lock critical: [ self findRecord: index ]
]

{ #category : 'accessing' }
DsKept >> records [
	"What is known of the partitions that are there, in their order."

	^ (lock critical: [ records values select: [ :each | each isThere ] ]) sort: [ :a :b | a index <= b index ]
]

{ #category : 'changing' }
DsKept >> renew [
	"What was kept is not what the code would make now. Answer the id under which the workers have it."

	^ lock critical: [
			  | old |
			  old := id.
			  id := self class nextId.
			  isPlanned := false.
			  records := Dictionary new.
			  old ]
]

{ #category : 'printing' }
DsKept >> report [
	"Answer a text that says how much of me there is, how large each partition is, how often it was used and where it is."

	^ (DsKeptReport on: self) text
]

{ #category : 'accessing' }
DsKept >> rows [

	^ self records inject: 0 into: [ :sum :each | sum + each rows ]
]

{ #category : 'initialization' }
DsKept >> setPool: aPool label: aString goesToDisk: aBoolean [

	pool := aPool.
	label := aString.
	goesToDisk := aBoolean
]

{ #category : 'accessing' }
DsKept >> skew [
	"How the largest partition compares with the others."

	^ DsSkew of: (self records collect: [ :each | each bytes ])
]

{ #category : 'planning' }
DsKept >> stepAt: offset [
	"Answer the step that keeps what goes through a branch."

	^ lock critical: [
			  isPlanned := true.
			  DsKeepStep id: id offset: offset goesToDisk: goesToDisk ]
]

{ #category : 'printing' }
DsKept >> title [

	^ 'Kept: ' , label
]

{ #category : 'accessing' }
DsKept >> uses [
	"How many tasks began from one of my partitions."

	^ (lock critical: [ records values ]) inject: 0 into: [ :sum :each | sum + each uses ]
]

{ #category : 'changing' }
DsKept >> worker: aWorker changed: aChange [
	"The change is an array: #memory, #disk or #gone, my id, the number of the partition, and for the first two its rows, its bytes, and what reads it: a DsMemoryPart or a DsPart. Answer the DsPart of a file that is not needed, or nil."

	^ lock critical: [
			  isDropped ifFalse: [
				  (records at: aChange third ifAbsentPut: [ DsKeptRecord index: aChange third ]) worker: aWorker changed: aChange ] ]
]
