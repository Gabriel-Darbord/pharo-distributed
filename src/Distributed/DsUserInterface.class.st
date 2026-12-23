"
I am for the windows of this image. While the process that draws them waits for a job, as it does when someone runs a job from a Playground, I let them live and show a progress bar. In any other process, and in an image without windows, I do nothing.

	DsUserInterface isWaiting ifTrue: [ DsUserInterface liveUntil: [ future isDone ] ]

I also keep the tables of an inspector up to date while a job runs.
"
Class {
	#name : 'DsUserInterface',
	#superclass : 'Object',
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'inspector' }
DsUserInterface class >> columnOf: anArray [
	"What has no value yet comes first when the rows are sorted."

	| value text |
	value := anArray second.
	text := anArray at: 3 ifAbsent: [ #asString ].
	^ (SpStringTableColumn
		   title: anArray first
		   evaluated: [ :each | (value value: each) ifNil: [ '-' ] ifNotNil: [ :found | text value: found ] ])
		  sortFunction: value ascending undefinedFirst;
		  yourself
]

{ #category : 'operations' }
DsUserInterface class >> during: aJob do: aBlock [
	"Evaluate the block in the process of the windows, several times each second while the job runs, and once afterwards. Answer the process that asks for it."

	^ [
		  [ aJob isRunning ] whileTrue: [
				  UIManager default defer: aBlock.
				  300 milliSeconds wait ].
		  UIManager default defer: aBlock ] forkNamed: 'Distributed: show a job'
]

{ #category : 'testing' }
DsUserInterface class >> isWaiting [
	"Whether the process that asks is the one that draws the windows."

	| process |
	process := UIManager default uiProcess.
	^ process isNotNil and: [ process == Processor activeProcess ]
]

{ #category : 'operations' }
DsUserInterface class >> liveUntil: aBlock [
	"Draw the windows and answer to who uses them until the block answers true."

	[ aBlock value ] whileFalse: [
			self currentWorld doOneCycle.
			10 milliSeconds wait ]
]

{ #category : 'operations' }
DsUserInterface class >> showing: aJob while: aBlock [
	"Answer what the block answers. Show the progress of the job when the windows wait for it."

	self isWaiting ifFalse: [ ^ aBlock value ].
	^ [ :bar |
		  | updater |
		  bar
			  title: 'Job ' , aJob number printString;
			  max: 100.
		  updater := self during: aJob do: [ bar current: (aJob progress * 100) truncated ].
		  aBlock ensure: [ updater terminate ] ] asJob run
]

{ #category : 'inspector' }
DsUserInterface class >> tableOf: aBlock columns: columns for: aJob builder: aBuilder [
	"Answer a table of what the block answers. It follows the job while it runs. A column is a title, a block for the value, which sorts the rows, and a block for the text of the value when there must be another one. The last column gets the space that is left."

	| table |
	table := aBuilder newTable.
	table beResizable.
	columns do: [ :each | table addColumn: (self columnOf: each) ].
	table columns allButLast do: [ :each |
			each
				width: 90;
				beNotExpandable ].
	table items: aBlock value.
	(aJob isNotNil and: [ aJob isRunning ]) ifTrue: [ self during: aJob do: [ table items: aBlock value ] ].
	^ table
]
