"
I write what a job did, or does now, as text: a line for each stage, with its time, what it read and wrote, and its slowest task. The plan follows.

	(DsJobReport on: pool jobs last) text

The sizes are those of what the tasks read and write in files between the stages.
"
Class {
	#name : 'DsJobReport',
	#superclass : 'Object',
	#instVars : [
		'job'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'inspector' }
DsJobReport class >> bytes: aBlock titled: aString [
	"Answer a column of a table for a number of bytes."

	^ {
		  aString.
		  aBlock.
		  [ :bytes | self textOfBytes: bytes ] }
]

{ #category : 'instance creation' }
DsJobReport class >> on: aJob [

	^ self new
		  setJob: aJob;
		  yourself
]

{ #category : 'inspector' }
DsJobReport class >> seconds: aBlock titled: aString [

	^ {
		  aString.
		  aBlock.
		  [ :seconds | self textOfSeconds: seconds ] }
]

{ #category : 'text' }
DsJobReport class >> textOfBytes: anInteger [

	^ anInteger = 0
		  ifTrue: [ '-' ]
		  ifFalse: [ anInteger humanReadableSISizeString ]
]

{ #category : 'text' }
DsJobReport class >> textOfSeconds: aNumberOrNil [

	^ aNumberOrNil ifNil: [ '-' ] ifNotNil: [ (aNumberOrNil printShowingDecimalPlaces: 2) , ' s' ]
]

{ #category : 'private' }
DsJobReport >> cellsOf: aStage [

	| counters |
	counters := aStage counters.
	^ {
		  aStage number printString.
		  aStage state.
		  ('{1}/{2}' format: {
				   aStage doneCount.
				   aStage taskCount }).
		  (aStage keptCount = 0
			   ifTrue: [ '-' ]
			   ifFalse: [ aStage keptCount printString ]).
		  (self class textOfSeconds: aStage seconds).
		  counters rowsRead printString.
		  counters rowsWritten printString.
		  (self class textOfBytes: counters bytesRead).
		  (self class textOfBytes: counters bytesWritten).
		  (self class textOfBytes: counters bytesSpilled).
		  aStage skew text.
		  (self slowestOf: aStage) }
]

{ #category : 'private' }
DsJobReport >> printSkewOn: aStream [
	"More workers do not help a stage that waits for one large task, so it gets a line of its own."

	job stages select: [ :each | each isSkewed ] thenDo: [ :each |
			aStream
				nextPutAll: ('Stage {1} is skewed: task {2} read {3} rows, the one in the middle {4}.' format: {
								 each number.
								 each largestTask name.
								 each skew largest.
								 each skew middle });
				cr ]
]

{ #category : 'private' }
DsJobReport >> printTableOn: aStream [

	(DsTextTable titles: self titles rows: (job stages collect: [ :each | self cellsOf: each ] as: Array)) printTableOn: aStream
]

{ #category : 'private' }
DsJobReport >> printTitleOn: aStream [

	aStream
		nextPutAll: 'Job ';
		print: job number;
		nextPutAll: ', ';
		nextPutAll: job state.
	job seconds ifNotNil: [ :seconds |
			aStream
				nextPutAll: ', ';
				nextPutAll: (self class textOfSeconds: seconds) ].
	job isRunning ifTrue: [
			aStream
				nextPutAll: ', ';
				print: (job progress * 100) truncated;
				nextPutAll: ' % done' ].
	aStream cr
]

{ #category : 'initialization' }
DsJobReport >> setJob: aJob [

	job := aJob
]

{ #category : 'private' }
DsJobReport >> slowestOf: aStage [
	"Its time tells more beside that of a task in the middle."

	| slowest |
	slowest := aStage slowestTask ifNil: [ ^ '' ].
	^ '{1}, middle {2}, {3}: {4}' format: {
			  (self class textOfSeconds: slowest seconds).
			  (self class textOfSeconds: aStage middleSeconds).
			  (' then ' join: slowest workerNames).
			  slowest label }
]

{ #category : 'accessing' }
DsJobReport >> text [

	^ String streamContents: [ :stream |
			  self printTitleOn: stream.
			  stream cr.
			  self printTableOn: stream.
			  self printSkewOn: stream.
			  stream
				  cr;
				  nextPutAll: job plan ]
]

{ #category : 'private' }
DsJobReport >> titles [

	^ #( 'stage' 'state' 'tasks' 'from kept' 'time' 'rows in' 'rows out' 'read' 'written' 'spilled' 'skew' 'slowest task' )
]
